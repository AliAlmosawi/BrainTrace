import Foundation
import FirebaseCore
import FirebaseAILogic

enum HintService {
    static func hint(for question: Question) async -> String {
        // 1) This device already has it
        if let cached = await HintCache.shared.hint(for: question) {
            print("Hint cache hit (device)")
            return cached
        }

        // 2) Somebody in the group already asked the AI
        if let shared = await HintStore.load(for: question) {
            print("Hint from shared store (Firestore)")
            await HintCache.shared.save(shared, for: question)
            return shared
        }

        // 3) In Xcode Previews Firebase is not configured, so use the static hint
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

            // 4) Only real AI answers are saved, on the device and in Firestore
            await HintCache.shared.save(text, for: question)
            HintStore.save(text, for: question)
            print("Hint from Gemini (saved to device and Firestore)")
            return text
        } catch {
            print("Hint error: \(error)")
            return question.hint
        }
    }
}
