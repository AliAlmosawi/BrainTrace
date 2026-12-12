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
        // TEMPORARY (Features #9 and #10): show the feature hub instead of the Gemini test text.
        // The Gemini test below still runs and prints its result to the console.
        // On merge, keep main's version of this file and drop this change.
        NavigationStack {
            FeatureDemoHubView()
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
