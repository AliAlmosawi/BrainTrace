import SwiftUI

struct PracticeFlowView: View {
    private enum Route: Hashable { case coach, level }

    @StateObject private var engine = AdaptiveDifficultyEngine(start: .medium,
                                                               floor: .medium,
                                                               ceiling: .expert)
    @StateObject private var progress = PracticeProgress()
    @State private var path: [Route] = []
    @State private var startGuided = false
    @State private var matchID = UUID()

    var body: some View {
        NavigationStack(path: $path) {
            BotPracticeView(engine: engine,
                            progress: progress,
                            startGuided: startGuided,
                            onShowCoach: { path.append(.coach) })
                .id(matchID)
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
