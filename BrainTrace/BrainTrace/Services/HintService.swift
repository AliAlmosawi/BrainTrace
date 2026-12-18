import Foundation
import FirebaseCore
import FirebaseAILogic

enum HintService {
    static func hint(for question: Question) async -> String {
        // 1) Already asked the AI for this question before? Reuse it.
        if let cached = await HintCache.shared.hint(for: question) {
            print("Hint cache hit")
            return cached
        }

        // 2) In Xcode Previews Firebase is not configured, so use the static hint
        guard FirebaseApp.app() != nil else { return question.hint }

        let ai = FirebaseAI.firebaseAI(backend: .googleAI())
        let model = ai.generativeModel(modelName: "gemini-3.5-flash-lite")

        let options = question.options.joined(separator: " | ")
        let prompt = """
        You are a friendly quiz coach. Give ONE short hint (maximum 20 words) \
        for this multiple-choice question. Do NOT reveal the answer and do NOT \
        say which option is correct.
        Question: \(question.text)
        Options: \(options)
        """

        do {
            let response = try await model.generateContent(prompt)
            let text = (response.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else { return question.hint }

            // 3) Only real AI answers are saved, so a failed request is retried next time
            await HintCache.shared.save(text, for: question)
            print("Hint from Gemini (saved)")
            return text
        } catch {
            print("Hint error: \(error)")
            return question.hint
        }
    }
}
