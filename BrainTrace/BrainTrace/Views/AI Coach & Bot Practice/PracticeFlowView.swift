import SwiftUI

/// Integration: shown full screen from Play (Practice / Guided practice)
/// and from Profile → Settings (AI Coach). The flow keeps its own NavigationStack,
/// and "Close" on the first screen dismisses it.
struct PracticeFlowView: View {
    enum Entry { case botPractice, coach, guidedPractice }

    private enum Route: Hashable { case coach, level }

    @StateObject private var engine: AdaptiveDifficultyEngine
    @StateObject private var progress = PracticeProgress()
    @State private var path: [Route] = []
    @State private var startGuided = false
    @State private var matchID = UUID()

    init(entry: Entry = .botPractice) {
        // Integration: stay inside the limits the player chose (levels 1–5 → Easy…Expert).
        let settings = PlayerStore.shared.settings
        let floor = Difficulty(rawValue: min(max(settings.startingLevel, 1), 4)) ?? .easy
        let ceiling = Difficulty(rawValue: min(max(settings.ceilingLevel, 1), 4)) ?? .expert
        // Feature 7: starts from this account's saved skill score (Logic first; the
        // practice screen switches subject when the player picks another topic).
        _engine = StateObject(wrappedValue: AdaptiveDifficultyEngine(start: floor,
                                                                     floor: floor,
                                                                     ceiling: max(floor, ceiling),
                                                                     subject: .logic,
                                                                     store: LearningStore.shared))
        _path = State(initialValue: entry == .coach ? [.coach] : [])
        _startGuided = State(initialValue: entry == .guidedPractice)
    }

    var body: some View {
        NavigationStack(path: $path) {
            BotPracticeView(engine: engine,
                            progress: progress,
                            startGuided: startGuided,
                            onShowCoach: { path.append(.coach) })
                .id(matchID)
                .announcesNewBadges()      // Feature 10: badges unlocked by this round
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: Route.self) { route in
                    switch route {
                    case .coach:
                        AICoachView(engine: engine,
                                    progress: progress,
                                    onStartGuided: startGuidedPractice,
                                    onShowLevel: { path.append(.level) })
                    case .level:
                        PracticeRecommendationView(engine: engine,
                                                   progress: progress,
                                                   onStartPractice: startGuidedPractice)
                    }
                }
        }
    }

    private func startGuidedPractice() {
        progress.startMatch()
        startGuided = true
        matchID = UUID()
        path = []
    }
}

#Preview {
    PracticeFlowView()
}
