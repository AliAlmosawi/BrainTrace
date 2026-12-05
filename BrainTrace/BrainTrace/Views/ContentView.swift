//
//  ContentView.swift
//  BrainTrace
//
//  Created by BP-36-201-08 on 23/11/2026.
//

import SwiftUI
import FirebaseAILogic

struct ContentView: View {
    @State private var text = ""

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                Text(text)

                // TEMPORARY entry to Feature #10 until Profile (#11) is merged.
                NavigationLink("Achievements & Progress") {
                    AchievementsShowcaseView()
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .task {
            let ai = FirebaseAI.firebaseAI(backend: .googleAI())
            let model = ai.generativeModel(modelName: "gemini-3.5-flash-lite")
            do {
                let response = try await model.generateContent("say Hi.")
                text = response.text ?? "No text in response."
            } catch {
                print("Firebase AI Error: \(error)")

                let nsError = error as NSError

                print("Error Domain: \(nsError.domain)")
                print("Error Code: \(nsError.code)")
                print("Error Details: \(nsError.userInfo)")

                text = "Error: \(error.localizedDescription)"
            }
        }
    }
}

#Preview {
    ContentView()
}
