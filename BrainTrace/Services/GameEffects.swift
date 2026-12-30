//
//  GameEffects.swift
//  BrainTrace
//
//  Additional feature A6 · Game Effects (Sayed Ali).
//  Short feedback for moments in a match: a vibration and a sound for a right or
//  wrong answer, and a celebration (vibration, sound and confetti) for a win or a
//  new badge. Players can switch sounds and vibration off in Settings. Sounds are
//  iOS system sounds, so they follow the silent switch, and confetti is skipped
//  when Reduce Motion is on.
//

import SwiftUI
import UIKit
import AudioToolbox

enum GameEffects {
    static let soundsKey = "braintrace.effects.sounds"
    static let hapticsKey = "braintrace.effects.haptics"

    private static var soundsOn: Bool { UserDefaults.standard.object(forKey: soundsKey) as? Bool ?? true }
    private static var hapticsOn: Bool { UserDefaults.standard.object(forKey: hapticsKey) as? Bool ?? true }

    // iOS system sounds (no audio files needed).
    private static let correctSound: SystemSoundID = 1057   // "tink"
    private static let wrongSound: SystemSoundID = 1053     // low "tock"
    private static let celebrateSound: SystemSoundID = 1025 // short fanfare

    /// A right answer.
    static func correct() {
        play(correctSound)
        notify(.success)
    }

    /// A wrong answer or running out of time.
    static func wrong() {
        play(wrongSound)
        notify(.error)
    }

    /// `correct()` or `wrong()`.
    static func answer(correct isCorrect: Bool) {
        isCorrect ? correct() : wrong()
    }

    /// A win or a new badge (pair with `.confetti(trigger:)` on screen).
    static func celebrate() {
        play(celebrateSound)
        guard hapticsOn else { return }
        let generator = UIImpactFeedbackGenerator(style: .heavy)
        generator.impactOccurred()
        Task {
            try? await Task.sleep(for: .milliseconds(150))
            generator.impactOccurred(intensity: 0.6)
        }
    }

    private static func play(_ sound: SystemSoundID) {
        guard soundsOn else { return }
        AudioServicesPlaySystemSound(sound)
    }

    private static func notify(_ type: UINotificationFeedbackGenerator.FeedbackType) {
        guard hapticsOn else { return }
        UINotificationFeedbackGenerator().notificationOccurred(type)
    }
}

// MARK: - Confetti

extension View {
    /// Bursts confetti over the view each time `trigger` changes to true.
    func confetti(trigger: Bool) -> some View {
        modifier(ConfettiModifier(trigger: trigger))
    }
}

private struct ConfettiModifier: ViewModifier {
    let trigger: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var burst: UUID?

    func body(content: Content) -> some View {
        content
            .overlay {
                if let burst, !reduceMotion {
                    ConfettiBurst()
                        .id(burst)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .onChange(of: trigger, initial: true) {
                guard trigger else { return }
                let id = UUID()
                burst = id
                Task {
                    try? await Task.sleep(for: .seconds(3))
                    if burst == id { burst = nil }
                }
            }
    }
}

/// About 80 pieces that fall and spin for under 3 seconds.
private struct ConfettiBurst: View {
    private struct Piece {
        let x: Double          // 0…1 across the screen
        let delay: Double
        let speed: Double      // screen heights per second
        let drift: Double
        let spin: Double
        let size: CGSize
        let color: Color
    }

    private let start = Date()
    private let pieces: [Piece] = (0..<80).map { _ in
        Piece(x: .random(in: 0...1),
              delay: .random(in: 0...0.4),
              speed: .random(in: 0.45...0.8),
              drift: .random(in: -40...40),
              spin: .random(in: 2...7),
              size: CGSize(width: .random(in: 6...10), height: .random(in: 10...16)),
              color: [.orange, .yellow, .blue, .pink, .green, .purple].randomElement() ?? .orange)
    }

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, size in
                let elapsed = timeline.date.timeIntervalSince(start)
                for piece in pieces {
                    let t = elapsed - piece.delay
                    guard t > 0 else { continue }
                    let y = -20 + t * piece.speed * size.height
                    guard y < size.height + 20 else { continue }
                    let x = piece.x * size.width + sin(t * 3) * piece.drift
                    var pieceContext = context
                    pieceContext.translateBy(x: x, y: y)
                    pieceContext.rotate(by: .radians(t * piece.spin))
                    pieceContext.opacity = max(0, 1 - t / 2.6)
                    let rect = CGRect(x: -piece.size.width / 2, y: -piece.size.height / 2,
                                      width: piece.size.width, height: piece.size.height)
                    pieceContext.fill(Path(roundedRect: rect, cornerRadius: 2), with: .color(piece.color))
                }
            }
        }
        .ignoresSafeArea()
    }
}

#Preview {
    Text("You won!")
        .font(.largeTitle.bold())
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .confetti(trigger: true)
}
