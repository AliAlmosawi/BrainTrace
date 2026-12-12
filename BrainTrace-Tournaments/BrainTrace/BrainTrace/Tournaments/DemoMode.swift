//
//  DemoMode.swift
//  BrainTrace
//
//  Created by BP-36-201-08 on 05/12/2026.
//

// ============================================================
// DEMO MODE: delete this file when real accounts are added.
// Then remove every place that uses it:
//   - TournamentView:        the `DemoRoleSwitcher()` line
//   - TournamentDetailView:  the `DemoTimeControls(...)` line
//   - PlaySessionView:       `DemoResults.lobbyNames` in the lobby list
//   - TournamentStore:       `results(for:)` calls `DemoResults.build`
//   - BrainTraceApp:         the seed data and `DemoSession`
// ============================================================

import SwiftUI
import Combine

// MARK: - Player / Admin switch

enum DemoRole: String, CaseIterable, Identifiable {
    case player = "Player"
    case admin = "Admin"

    var id: String { rawValue }
}

@MainActor
final class DemoSession: ObservableObject {
    @Published var role: DemoRole {
        didSet { UserDefaults.standard.set(role.rawValue, forKey: "demo.role") }
    }

    var isAdmin: Bool { role == .admin }

    init() {
        let saved = UserDefaults.standard.string(forKey: "demo.role") ?? ""
        role = DemoRole(rawValue: saved) ?? .player
    }
}

struct DemoRoleSwitcher: View {
    @EnvironmentObject private var session: DemoSession
    @EnvironmentObject private var store: TournamentStore

    var body: some View {
        HStack(spacing: 10) {
            Text("DEMO · View as")
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(.btPurpleText)

            Picker("View as", selection: $session.role) {
                ForEach(DemoRole.allCases) { role in
                    Text(role.rawValue).tag(role)
                }
            }
            .pickerStyle(.segmented)

            Button {
                store.reset(to: Tournament.demoSamples())
            } label: {
                Image(systemName: "arrow.counterclockwise")
                    .foregroundColor(.btPurpleText)
            }
            .accessibilityLabel("Reset demo data")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 14).fill(Color.btLavenderFill.opacity(0.6))
        )
    }
}

// MARK: - Time controls (so you don't wait hours to test a tournament)

struct DemoTimeControls: View {
    let tournament: Tournament
    @EnvironmentObject private var store: TournamentStore

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("DEMO · TIME CONTROLS")
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(.btPurpleText)

            HStack(spacing: 8) {
                control("Lobby in 20s") {
                    store.reschedule(tournament, to: Date().addingTimeInterval(20))
                }
                control("Start now") {
                    store.reschedule(tournament, to: Date().addingTimeInterval(-1))
                }
                control("End now") {
                    store.reschedule(tournament, to: Date().addingTimeInterval(-Double(tournament.durationMinutes) * 60 - 60))
                }
            }
        }
        .btCard(fill: Color.btLavenderFill.opacity(0.6))
    }

    private func control(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.btPurpleText)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .background(Capsule().fill(Color.white))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Simulated learners (only you exist on this device)

enum DemoResults {
    static let lobbyNames = ["Maya", "Jules", "Omar"]

    private static let names = ["Nora S.", "Eli", "Sana Z.", "Maya", "Jules", "Omar",
                                "Lina", "Tariq", "Hana", "Yusuf", "Mira", "Zayed"]

    private struct SeededGenerator: RandomNumberGenerator {
        var state: UInt64

        mutating func next() -> UInt64 {
            state &+= 0x9E3779B97F4A7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
            z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
            return z ^ (z >> 31)
        }
    }

    /// Builds standings and chart data. The simulated learners are always the same for a
    /// given tournament, so the charts don't change every time you open them.
    static func build(for tournament: Tournament, you attempt: Attempt?) -> TournamentResults {
        let total = tournament.questions.count
        guard total > 0 else { return TournamentResults() }

        var seed: UInt64 = 5381
        for byte in tournament.id.uuidString.utf8 { seed = seed &* 33 &+ UInt64(byte) }
        var rng = SeededGenerator(state: seed)

        // Each question gets its own difficulty.
        let difficulty = (0..<total).map { _ in Double.random(in: 0.45...0.95, using: &rng) }

        var learners: [(name: String, flags: [Bool], isYou: Bool)] = []
        let others = max(0, tournament.participantCount - (attempt == nil ? 0 : 1))

        for i in 0..<others {
            let flags = difficulty.map { Double.random(in: 0...1, using: &rng) < $0 }
            let base = names[i % names.count]
            let name = i < names.count ? base : "\(base) \(i / names.count + 1)"
            learners.append((name, flags, false))
        }

        if let attempt, attempt.isFinished {
            let flags = tournament.questions.map { attempt.answers[$0.id] == $0.correctIndex }
            learners.append(("You", flags, true))
        }

        let corrects = learners.map { learner in learner.flags.filter { $0 }.count }

        let standings: [Standing] = learners.enumerated().map { index, learner in
            let correct = corrects[index]
            let rank = 1 + corrects.filter { $0 > correct }.count   // ties share a place
            return Standing(name: learner.name, correct: correct, rank: rank, isYou: learner.isYou)
        }
        .sorted { ($0.rank, $0.name) < ($1.rank, $1.name) }

        let accuracy: [Double] = (0..<total).map { q in
            guard !learners.isEmpty else { return 0 }
            return Double(learners.filter { $0.flags[q] }.count) / Double(learners.count)
        }

        let buckets = (0...total).map { c in
            ScoreBucket(correct: c, learners: corrects.filter { $0 == c }.count)
        }

        let average = corrects.isEmpty ? 0 : Double(corrects.reduce(0, +)) / Double(corrects.count)

        return TournamentResults(standings: standings,
                                 totalQuestions: total,
                                 accuracyPerQuestion: accuracy,
                                 scoreBuckets: buckets,
                                 averageCorrect: average)
    }
}

// MARK: - Sample tournaments and questions

extension Tournament {
    static func demoSamples() -> [Tournament] {
        func hours(_ h: Double) -> Date { Date().addingTimeInterval(h * 3600) }

        return [
            Tournament(title: "Build a better tomorrow",
                       summary: "Reason through clean energy, resilient systems and responsible innovation.",
                       sdg: "SDG 9", topic: "Industry and innovation", subject: "Logic",
                       minLevel: 2, maxLevel: 4, secondsPerQuestion: 30,
                       capacity: 200, participantCount: 128, startsAt: hours(2),
                       durationMinutes: 20, inviteCode: "BTBUILD",
                       questions: energyQuestions()),
            Tournament(title: "Learning without limits",
                       summary: "Questions on access to quality education.",
                       sdg: "SDG 4", topic: "Education access", subject: "Science",
                       minLevel: 1, maxLevel: 3, secondsPerQuestion: 30,
                       capacity: 150, participantCount: 84, startsAt: hours(26),
                       durationMinutes: 15, inviteCode: "BTLEARN",
                       questions: educationQuestions()),
            Tournament(title: "A fairer starting line",
                       summary: "Explore what equal opportunity really takes.",
                       sdg: "SDG 10", topic: "Reduced inequalities", subject: "Tech",
                       minLevel: 2, maxLevel: 4, secondsPerQuestion: 30,
                       capacity: 100, participantCount: 56, startsAt: hours(72),
                       durationMinutes: 20, inviteCode: "BTFAIR",
                       questions: fairnessQuestions()),
            Tournament(title: "A future worth building",
                       summary: "Judge evidence behind solar microgrids and inclusive internet access.",
                       sdg: "SDG 9", topic: "Industry and innovation", subject: "Logic",
                       minLevel: 2, maxLevel: 4, secondsPerQuestion: 30,
                       capacity: 200, participantCount: 129, startsAt: hours(-48),
                       durationMinutes: 20, inviteCode: "BTFUTURE",
                       questions: energyQuestions())
        ]
    }
}

private func makeQuestion(_ text: String, _ options: [String], correct: Int,
                          _ explanationTitle: String, _ explanation: String,
                          _ tipTitle: String, _ tip: String) -> Question {
    Question(text: text, options: options, correctIndex: correct,
             explanationTitle: explanationTitle, explanation: explanation,
             tipTitle: tipTitle, tip: tip)
}

private func energyQuestions() -> [Question] {
    [
        makeQuestion("Every solar microgrid in a pilot has battery storage. Pine village uses one of these microgrids. What must be true?",
                     ["Pine village's microgrid has battery storage.",
                      "Every village uses a solar microgrid.",
                      "Only Pine village has battery storage."],
                     correct: 0,
                     "Apply the rule to the example",
                     "Pine uses a microgrid in the pilot. Since all pilot microgrids have storage, Pine's does too.",
                     "Stay within the evidence",
                     "B extends the claim to every village. C adds “only.” Neither is supported by the pilot's rule."),
        makeQuestion("Demand for power peaks at 7 pm, but solar output peaks at noon. Which tool best closes the gap?",
                     ["Storing midday solar energy in batteries for the evening",
                      "Switching all lights off at noon",
                      "Waiting for demand to fall"],
                     correct: 0,
                     "Match supply to demand",
                     "Storage moves energy from when it is made to when it is needed.",
                     "Check the cause",
                     "B and C ignore the timing mismatch the operator describes."),
        makeQuestion("“Efficient appliances use less electricity for the same task.” Which conclusion follows?",
                     ["An efficient appliance can do the same task with less electricity.",
                      "An efficient appliance always costs less to buy.",
                      "An efficient appliance never breaks down."],
                     correct: 0,
                     "Keep to the claim",
                     "The statement is only about electricity used for a task.",
                     "Don't add claims",
                     "B adds a claim about price and C about reliability. The statement says neither."),
        makeQuestion("A report finds that villages with new solar microgrids have more evening study hours. What is the safest conclusion?",
                     ["Evening study hours and microgrids go together in this report.",
                      "Microgrids caused every student to improve.",
                      "Solar power is the only way to study at night."],
                     correct: 0,
                     "A link is not proof of cause",
                     "The report shows the two happen together, not that one caused the other.",
                     "Watch for strong words",
                     "B claims cause for every student and C says “only.” The report supports neither."),
        makeQuestion("All resilient systems can recover from shocks. This water network is resilient. What follows?",
                     ["This water network can recover from shocks.",
                      "All networks are resilient.",
                      "Only water networks can recover from shocks."],
                     correct: 0,
                     "Apply the rule",
                     "The rule covers every resilient system, and the water network is one.",
                     "Don't reverse the rule",
                     "B and C stretch the rule beyond what it says.")
    ]
}

private func educationQuestions() -> [Question] {
    [
        makeQuestion("A school reports: “Every student with a library card borrowed a book.” Sam has a library card. What must be true?",
                     ["Sam borrowed a book.",
                      "Every student has a library card.",
                      "Only Sam borrowed a book."],
                     correct: 0,
                     "Apply the rule",
                     "The rule covers everyone with a card, and Sam has one.",
                     "Stay within the evidence",
                     "B and C claim more than the report says."),
        makeQuestion("Which data would best show whether a free tutoring program improves access to education?",
                     ["Attendance and test results before and after the program",
                      "The number of posters printed",
                      "Opinions from people who never joined"],
                     correct: 0,
                     "Match evidence to the question",
                     "Before-and-after results show whether things changed for learners.",
                     "Weak evidence",
                     "Posters and outside opinions say little about learning or access."),
        makeQuestion("A village builds a school, but teachers cannot reach it in the rainy season. What is the biggest barrier to learning?",
                     ["Getting teachers to the school",
                      "Having too many books",
                      "Students being too curious"],
                     correct: 0,
                     "Find the real barrier",
                     "The problem described is access for teachers.",
                     "Stay on topic",
                     "B and C are not mentioned in the situation."),
        makeQuestion("More girls attend school after fees are removed. What is the safest conclusion?",
                     ["Removing fees is linked to higher attendance.",
                      "Fees were the only barrier.",
                      "All children now attend school."],
                     correct: 0,
                     "Say only what the evidence shows",
                     "Attendance rose after fees were removed, so the two are linked.",
                     "Watch for strong words",
                     "B says “only” and C says “all.” The evidence supports neither.")
    ]
}

private func fairnessQuestions() -> [Question] {
    [
        makeQuestion("A city adds buses to a neighborhood that had none. Which measure best shows reduced inequality of access?",
                     ["The share of residents within ten minutes of a bus stop",
                      "The number of buses bought",
                      "The color of the buses"],
                     correct: 0,
                     "Measure the outcome",
                     "Access is about how many people can actually reach a stop.",
                     "Inputs are not outcomes",
                     "Buying buses or choosing colors doesn't show who can use them."),
        makeQuestion("Two groups have the same average income, but one has far more variation. What does the average hide?",
                     ["How unevenly income is spread",
                      "The total population",
                      "Nothing at all"],
                     correct: 0,
                     "Look beyond the average",
                     "Equal averages can still hide very different spreads.",
                     "Averages can mislead",
                     "B is a different measure, and C ignores the difference described."),
        makeQuestion("Every applicant gets the same form. Is the process automatically fair?",
                     ["Not necessarily; access to the form may differ.",
                      "Yes, always.",
                      "Only if the form is long."],
                     correct: 0,
                     "Equal treatment vs equal access",
                     "A identical form doesn't help people who can't reach it.",
                     "Avoid absolutes",
                     "B says “always” and C links fairness to length, which makes no sense."),
        makeQuestion("A scholarship is open to everyone, but applications are only online. Who might be left out?",
                     ["People without reliable internet",
                      "People who own laptops",
                      "People who enjoy forms"],
                     correct: 0,
                     "Spot the hidden barrier",
                     "An online-only process can exclude people who can't get online.",
                     "Check who is affected",
                     "B and C describe people who are not disadvantaged by the process.")
    ]
}
