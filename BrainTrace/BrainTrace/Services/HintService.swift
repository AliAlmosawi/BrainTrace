//
//  HintService.swift
//  BrainTrace
//
//  Created by Ali Hubail on 12/12/26.
//

import FirebaseCore
import FirebaseAILogic

enum HintService {
    static func hint(for question: Question) async -> String {
        // In Xcode Previews Firebase is not configured, so use the static hint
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
            return response.text ?? question.hint
        } catch {
            print("Hint error: \(error)")
            return question.hint
        }
    }
}
