//
//  TournamentAI.swift
//  BrainTrace
//
//  Admin "Generate questions" for tournaments (Feature 13, using Feature 6's Gemini setup).
//  Unlike the AI Studio generator (multiple choice / true-false only), this one can
//  write every tournament question type: multiple choice, true or false, fill in the
//  blank, pick all that apply and put in order. Each question is checked with the
//  same rules as the manual editor (TournamentStore.validated), and its answer is worked
//  out a second time (AnswerChecker), before the admin sees it.
//

import Foundation
import FirebaseCore
import FirebaseAILogic

enum TournamentAI {
    struct Request {
        var subjectName: String
        var level: Int                 // 1–4
        var count: Int
        var kind: QuestionKind?        // nil = a mix of types
        var topic: String
        var avoid: [String] = []
        /// (set, of): which of the batches made at the same time this is, so each covers a different part of the topic.
        var part: (Int, Int)? = nil
    }

    struct Result {
        var questions: [TournamentQuestion]
        var removed: Int
        /// Questions whose answers the AI couldn't check a second time.
        var unchecked = 0
        /// The AI's requests-per-minute limit was reached before every question was made.
        var hitLimit = false
    }

    /// JSON shape Gemini answers with.
    fileprivate struct Response: Decodable { let questions: [Item] }
    fileprivate struct Item: Decodable {
        let kind: String
        let question: String
        let options: [String]?
        let correctIndex: Int?
        let correctIndices: [Int]?
        let acceptedAnswers: [String]?
        let explanation: String?
    }

    private static var model: GenerativeModel {
        let item = Schema.object(properties: [
            "kind": .enumeration(values: QuestionKind.allCases.map(\.rawValue),
                                 description: "The question type"),
            "question": .string(description: "The question or statement. Fill in the blank: use ___ for the gap."),
            // maxItems keeps the AI from writing endless option lists (seen in testing:
            // one question ran to dozens of options and the call timed out).
            "options": .array(items: .string(), description: """
                multipleChoice and multiSelect: 4 to 6 different options. trueFalse: ["True", "False"]. \
                ordering: 3-6 items in the CORRECT order. fillBlank: leave empty.
                """, minItems: 0, maxItems: maxOptions),
            "correctIndex": .integer(description: "multipleChoice / trueFalse: 0-based index of the right option (True = 0, False = 1). Every other type: -1."),
            "correctIndices": .array(items: .integer(), description: "multiSelect: 0-based indexes of every right option (2 or more). Every other type: empty.",
                                     maxItems: maxOptions - 1),
            "acceptedAnswers": .array(items: .string(), description: "fillBlank: the answer, plus other accepted spellings. Every other type: empty.",
                                      maxItems: 5),
            "explanation": .string(description: "1-2 sentences on why the answer is right")
        ])      // Nothing is optional: the AI left out the right answer whenever it was allowed to.
        let schema = Schema.object(properties: ["questions": .array(items: item)])
        return FirebaseAI.firebaseAI(backend: .googleAI()).generativeModel(
            modelName: QuestionGenerator.modelName,
            generationConfig: GenerationConfig(responseMIMEType: "application/json", responseSchema: schema))
    }

    /// The most questions one Generate can make.
    static let maxCount = 100
    /// Answer choices for multiple choice and pick-all questions.
    static let minOptions = 4, maxOptions = 6
    /// Questions asked for per AI call. All batches are sent at the same time. Kept fairly
    /// large because the free AI plan allows only 15 requests a minute: 100 questions are
    /// 5 calls, 25 are 2, 10 are 1, and each has a second call that checks the answers.
    private static let batchSize = 20

    /// Makes `request.count` questions. The batches run side by side, so 25 questions take
    /// about as long as 10. Questions dropped by the check (or repeated across batches) are
    /// topped up in another parallel round. `progress` reports how many are ready.
    static func generate(_ request: Request,
                         progress: @escaping @MainActor (Int) -> Void = { _ in }) async throws -> Result {
        #if DEBUG
        let usesFake = fakeBatch != nil
        #else
        let usesFake = false
        #endif
        guard FirebaseApp.app() != nil || usesFake else { return sample(request) }   // Xcode Previews

        let target = min(max(request.count, 1), maxCount)
        var kept: [TournamentQuestion] = []
        var seen = Set(request.avoid.map { $0.lowercased() })
        var removed = 0
        var unchecked = Set<UUID>()
        var failedRounds = 0
        var lastError: Error = GeneratorError.empty

        let startedAt = Date()
        let deadline = startedAt.addingTimeInterval(totalLimit)
        var calls = 0

        var round = 0

        // Stop after 4 rounds in a row give nothing, so a bad topic can't loop forever.
        // Also stop at the overall time limit, or when the admin taps Stop (task cancelled).
        var hitLimit = false
        while kept.count < target && failedRounds < 4 && !hitLimit && Date() < deadline && !Task.isCancelled {
            round += 1
            let missing = target - kept.count
            var parts = Int((Double(missing) / Double(batchSize)).rounded(.up))
            // Topping up the last few: ask two batches at once, so one slow or failed
            // call doesn't hold up the end (each asks for spares, extras are dropped).
            if round > 1 && missing > 1 { parts = max(parts, 2) }
            let base = missing / parts, extra = missing % parts
            let batches: [Request] = (0..<parts).map { i in
                var batch = request
                batch.count = base + (i < extra ? 1 : 0)
                batch.avoid = kept.map(\.text) + request.avoid      // newest first, so they're never cut off
                batch.part = parts > 1 ? (i + 1, parts) : nil
                return batch
            }

            calls += batches.count
            var gotAny = false
            var appCheckFailed = false
            await withTaskGroup(of: Swift.Result<Result, Error>.self) { group in
                for batch in batches {
                    group.addTask {
                        do { return .success(try await makeBatch(batch)) } catch { return .failure(error) }
                    }
                }
                for await outcome in group {
                    switch outcome {
                    case .success(let result):
                        removed += result.removed
                        // Batches run at the same time, so drop repeats between them here.
                        for question in result.questions where kept.count < target {
                            guard seen.insert(question.text.lowercased()).inserted else { removed += 1; continue }
                            kept.append(question)
                            if result.unchecked > 0 { unchecked.insert(question.id) }
                            gotAny = true
                        }
                        progress(min(kept.count, target))
                    case .failure(let error):
                        if error is CancellationError { continue }
                        if error is AppCheckError { appCheckFailed = true }
                        if error is RateLimited { hitLimit = true }      // asking again now only makes it worse
                        lastError = error
                    }
                }
            }
            if appCheckFailed && kept.isEmpty { throw AppCheckError() }  // can't succeed on this device
            failedRounds = gotAny ? 0 : failedRounds + 1
        }
        print("Tournament AI: \(min(kept.count, target))/\(target) questions in "
              + String(format: "%.1f", Date().timeIntervalSince(startedAt))
              + "s · \(round) round(s), \(calls) call(s), \(removed) dropped\(Task.isCancelled ? " · stopped" : "")")
        // Stopped with nothing ready: no error message, the admin chose to stop.
        if kept.isEmpty && Task.isCancelled { throw CancellationError() }
        guard !kept.isEmpty else { throw lastError }
        return Result(questions: Array(kept.prefix(target)), removed: removed, unchecked: unchecked.count,
                      hitLimit: hitLimit && kept.count < target)
    }

    /// One AI call may take at most this long before it's dropped and tried again.
    /// Without it a call that never answers left the screen stuck (e.g. on "8 of 25").
    private static let callLimit: TimeInterval = 40
    /// The whole Generate stops after this; whatever is ready by then is shown.
    private static let totalLimit: TimeInterval = 90

    /// One batch: the AI, or in Debug a stand-in used to check the batching offline.
    private static func makeBatch(_ request: Request) async throws -> Result {
        #if DEBUG
        if let fakeBatch { return try await fakeBatch(request) }
        #endif
        return try await generateBatch(request)
    }

    #if DEBUG
    /// Debug only: replaces the AI call so counts, top-ups and timeouts can be checked offline.
    nonisolated(unsafe) static var fakeBatch: (@Sendable (Request) async throws -> Result)?
    #endif

    /// One AI call (retried once).
    private static func generateBatch(_ request: Request) async throws -> Result {
        var lastError = GeneratorError.empty
        let text = prompt(request)
        for _ in 0..<2 {
            try Task.checkCancellation()
            do {
                let response = try await withTimeout(callLimit) { try await model.generateContent(text) }
                guard let text = response.text, !text.isEmpty else { throw GeneratorError.empty }
                let result = await doubleCheck(check(try decode(text).questions, request: request))
                if !result.questions.isEmpty { return result }
                lastError = .noUsable(result.removed)
            } catch let error as GeneratorError {
                lastError = error
            } catch is CancellationError {
                throw CancellationError()                          // Stop tapped
            } catch is TimedOut {
                print("Tournament AI call timed out after \(Int(callLimit)) s, retrying")
                lastError = .unavailable
            } catch {
                let description = "\(error)"
                print("Tournament AI error: \(description.prefix(300))")
                // A device that isn't registered with Firebase App Check can never succeed,
                // so say so instead of the general "couldn't be reached".
                if description.contains("App Check") { throw AppCheckError() }
                // 429: the AI's requests-per-minute limit (free plan: 15) or it's overloaded.
                if description.contains("429") || description.contains("resourceExhausted") {
                    throw RateLimited(seconds: RateLimited.wait(in: description))
                }
                lastError = .unavailable
            }
        }
        throw lastError
    }

    struct TimedOut: Error {}

    /// The AI said "too many requests" (free plan: 15 a minute).
    struct RateLimited: LocalizedError {
        var seconds: Int

        var errorDescription: String? {
            "The AI has had too many requests in the last minute. Try again in about \(max(seconds, 10)) seconds."
        }

        /// Reads "retry in 45.1s" from the AI's message; 60 s if it doesn't say.
        static func wait(in message: String) -> Int {
            guard let range = message.range(of: #"retry in ([0-9.]+)s"#, options: .regularExpression) else { return 60 }
            let number = message[range].filter { $0.isNumber || $0 == "." }
            return Int((Double(number) ?? 60).rounded(.up))
        }
    }

    /// Runs `operation`, but gives up after `seconds` or as soon as the calling task is
    /// cancelled, even if the operation itself ignores cancellation (a network call
    /// that never answers). The late answer, if any, is thrown away.
    static func withTimeout<T: Sendable>(_ seconds: TimeInterval,
                                         _ operation: @escaping @Sendable () async throws -> T) async throws -> T {
        let box = ResumeOnce<T>()
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                box.set(continuation)
                let work = Task { do { box.resume(.success(try await operation())) } catch { box.resume(.failure(error)) } }
                let timer = Task {
                    try? await Task.sleep(for: .seconds(seconds))
                    box.resume(.failure(TimedOut()))
                }
                box.onFinish = { work.cancel(); timer.cancel() }
            }
        } onCancel: {
            box.resume(.failure(CancellationError()))
        }
    }

    /// Resumes a continuation exactly once, whichever of answer / timeout / Stop comes first.
    nonisolated private final class ResumeOnce<T: Sendable>: @unchecked Sendable {
        private let lock = NSLock()
        private var continuation: CheckedContinuation<T, Error>?
        private var early: Swift.Result<T, Error>?          // Stop tapped before the call began
        private var done = false
        var onFinish: (() -> Void)?

        func set(_ c: CheckedContinuation<T, Error>) {
            lock.lock()
            if let early { lock.unlock(); c.resume(with: early); return }
            continuation = c
            lock.unlock()
        }

        func resume(_ result: Swift.Result<T, Error>) {
            lock.lock()
            guard !done else { lock.unlock(); return }
            done = true
            guard let c = continuation else { early = result; lock.unlock(); return }
            continuation = nil
            let finish = onFinish
            lock.unlock()
            finish?()
            c.resume(with: result)
        }
    }

    struct AppCheckError: LocalizedError {
        var errorDescription: String? {
            "This device isn't allowed to use the AI yet. Its Firebase App Check debug token needs to be added in the Firebase console."
        }
    }

    // MARK: Prompt

    private static func typeRule(_ kind: QuestionKind?) -> String {
        guard let kind else {
            return "Use a mix of types (multipleChoice, trueFalse, fillBlank, multiSelect, ordering), at least one of each when the count allows."
        }
        return "Every question must be of type \(kind.rawValue) (\(kind.title))."
    }

    /// Batches are written at the same time and can't see each other, so each gets its own slice of the topic.
    private static func partRule(_ part: (Int, Int)?) -> String {
        guard let (set, of) = part else { return "" }
        return """
        This is set \(set) of \(of), written at the same time as the others. To avoid overlap, split the topic \
        into \(of) different sub-areas and write only about sub-area number \(set).

        """
    }

    static func prompt(_ r: Request) -> String {
        let avoid = r.avoid.isEmpty ? "" : "Do not repeat or reword these existing questions:\n"
            + r.avoid.prefix(60).map { "- \($0)" }.joined(separator: "\n") + "\n"
        return """
        You write questions for a Brain Trace quiz tournament. Players of every ability take part, \
        so match the difficulty exactly.

        Subject: \(r.subjectName)
        Topic: \(r.topic)
        Difficulty: level \(r.level) of 4 (1 = easy, one step, everyday words; 2 = school level; \
        3 = needs real understanding; 4 = expert, subtle details).
        Number of questions: \(r.count + 3)
        \(typeRule(r.kind))

        \(avoid)\(partRule(r.part))
        How each type works:
        - multipleChoice: 4 to 6 different options, exactly one right (correctIndex). Put the right \
        answer at a random position, not always first.
        - trueFalse: a statement; options ["True", "False"]; correctIndex 0 if true, 1 if false. About half should be false.
        - fillBlank: the question contains ___ where one word or number is missing; acceptedAnswers holds \
        the answer and other spellings (e.g. "10", "ten"). No options.
        - multiSelect: 4 to 6 different options with 2 or more right (not all); correctIndices lists them.
        - ordering: options are 3-6 items written in the correct order (e.g. events oldest first, \
        steps first to last). Say in the question what the order is.

        Rules:
        - Short, clear, factual and suitable for a classroom. Plain English, no markdown.
        - Wrong options must be believable. Never "All of the above" or "None of the above".
        - Every question tests a different idea.
        - explanation: 1-2 sentences on why the answer is right.
        If the topic is unsafe or offensive, return {"questions": []}.
        """
    }

    // MARK: Checking

    /// Drops questions whose marked answer isn't the one the AI gives when it's asked again.
    /// If that second request doesn't work, the questions are kept and counted as unchecked.
    private static func doubleCheck(_ result: Result) async -> Result {
        let verdicts = await AnswerChecker.check(result.questions.map { question in
            let marked: Set<Int> = switch question.kind {
            case .multipleChoice, .trueFalse: [question.correctIndex]
            case .multiSelect: Set(question.correctIndices)
            case .fillBlank, .ordering: []
            }
            return AnswerChecker.Item(text: question.text, options: question.options, marked: marked,
                                      isOrdering: question.kind == .ordering, accepted: question.acceptedAnswers)
        })
        var result = result
        guard let verdicts else { result.unchecked = result.questions.count; return result }
        let agreed = zip(result.questions, verdicts).filter { $0.1 != false }.map(\.0)
        result.removed += result.questions.count - agreed.count
        result.questions = agreed
        return result
    }

    fileprivate static func check(_ items: [Item], request: Request) -> Result {
        var kept: [TournamentQuestion] = []
        var removed = 0
        var seen = Set(request.avoid.map { $0.lowercased() })
        let banned = ["all of the above", "none of the above"]

        for item in items {
            guard let kind = QuestionKind(rawValue: item.kind),
                  request.kind == nil || request.kind == kind,
                  hasAnswer(item, kind: kind) else { removed += 1; continue }
            let draft = TournamentQuestion(kind: kind,
                                           text: item.question,
                                           options: item.options ?? [],
                                           correctIndex: item.correctIndex ?? -1,   // never guess "A"
                                           correctIndices: item.correctIndices ?? [],
                                           acceptedAnswers: item.acceptedAnswers ?? [],
                                           explanation: item.explanation ?? "")
            // Same rules as the manual editor; also tidies options and answers.
            guard let question = try? TournamentStore.validated(draft),
                  !seen.contains(question.text.lowercased()),
                  !question.options.contains(where: { banned.contains($0.lowercased()) }),
                  hasGoodOptions(question) else { removed += 1; continue }
            seen.insert(question.text.lowercased())
            kept.append(question)
        }
        // The AI is asked for 3 spare. They're all returned: generate() uses spares to fill
        // gaps left by other batches and stops at the count, so fewer top-up rounds are needed.
        return Result(questions: kept, removed: removed)
    }

    /// The AI must say which answer is right. Before, a missing correctIndex silently
    /// became 0, so option A was marked right even when it was wrong.
    private static func hasAnswer(_ item: Item, kind: QuestionKind) -> Bool {
        let count = item.options?.count ?? 0
        switch kind {
        case .multipleChoice, .trueFalse:
            guard let index = item.correctIndex else { return false }
            return kind == .trueFalse ? (0...1).contains(index) : (0..<count).contains(index)
        case .multiSelect:
            let picks = Set(item.correctIndices ?? [])
            return picks.count >= 2 && picks.count < count && picks.allSatisfy { (0..<count).contains($0) }
        case .fillBlank:
            return !(item.acceptedAnswers ?? []).isEmpty
        case .ordering:
            return true
        }
    }

    /// Multiple choice and pick-all: 4–6 different choices. Put in order: 3–6 items.
    private static func hasGoodOptions(_ question: TournamentQuestion) -> Bool {
        let distinct = Set(question.options.map { $0.lowercased() }).count
        guard distinct == question.options.count else { return false }        // no repeated choices
        switch question.kind {
        case .multipleChoice, .multiSelect: return (minOptions...maxOptions).contains(distinct)
        case .ordering: return (3...maxOptions).contains(distinct)
        case .trueFalse, .fillBlank: return true
        }
    }

    fileprivate static func decode(_ text: String) throws -> Response {
        var json = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if let start = json.firstIndex(of: "{"), let end = json.lastIndex(of: "}") {
            json = String(json[start...end])
        }
        guard let data = json.data(using: .utf8),
              let value = try? JSONDecoder().decode(Response.self, from: data) else {
            throw GeneratorError.unreadable
        }
        return value
    }

    /// Previews have no Firebase: one sample of each type instead of using AI quota.
    private static func sample(_ request: Request) -> Result {
        let all = [
            TournamentQuestion(kind: .multipleChoice, text: "Which change would make ice melt fastest?",
                               options: ["Crushing it", "Painting it white", "Freezing it again", "Covering it in foil"],
                               correctIndex: 0, explanation: "Smaller pieces have more surface touching warm air."),
            TournamentQuestion(kind: .trueFalse, text: "Sound travels faster in air than in water.",
                               options: ["True", "False"], correctIndex: 1,
                               explanation: "Sound moves about four times faster in water."),
            TournamentQuestion(kind: .fillBlank, text: "Water boils at ___ °C at sea level.",
                               options: [], acceptedAnswers: ["100", "one hundred"],
                               explanation: "At normal air pressure water boils at 100 °C."),
            TournamentQuestion(kind: .multiSelect, text: "Which of these are mammals?",
                               options: ["Whale", "Shark", "Bat", "Penguin"], correctIndices: [0, 2],
                               explanation: "Whales and bats feed their young milk."),
            TournamentQuestion(kind: .ordering, text: "Put these in order from smallest to largest.",
                               options: ["Atom", "Cell", "Organ", "Body"],
                               explanation: "Atoms make cells, cells make organs, organs make a body.")
        ]
        let picked = all.filter { request.kind == nil || $0.kind == request.kind }
        return Result(questions: Array(picked.prefix(request.count)), removed: 0)
    }
}
