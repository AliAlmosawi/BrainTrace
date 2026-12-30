import SwiftUI

// MARK: - Extra colors from the Figma frames
extension Color {
    static let bpLavender     = Color.btWarmTint    // second accent (matches the shared theme)
    static let bpLavenderText = Color.btWarmText
    static let bpRose         = Color.btDangerTint  // wrong answers
    static let bpRoseText     = Color.btDanger
}

extension View {
    func practiceCard(_ color: Color = Color.btSurface, radius: CGFloat = 20) -> some View {
        self
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            .background(RoundedRectangle(cornerRadius: radius).fill(color).btSoftShadow())
    }
}

struct PracticeBackground: View {
    var body: some View {
        LinearGradient(colors: [Color.btBgTop, Color.btBgBottom],
                       startPoint: .top,
                       endPoint: .bottom)
    }
}

// MARK: - Header ("Brain Trace" with optional leading icon and trailing text)
struct PracticeHeader: View {
    var leadingSystemImage: String? = nil
    var leadingAction: () -> Void = {}
    var trailingTitle: String? = nil
    var trailingAction: () -> Void = {}

    var body: some View {
        ZStack {
            Text("Brain Trace")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.btTextDark)
            HStack {
                if let image = leadingSystemImage {
                    Button(action: leadingAction) {
                        Image(systemName: image)
                            .foregroundStyle(Color.btPrimary)
                            .frame(width: 32, height: 32)
                    }
                }
                Spacer()
                if let title = trailingTitle {
                    Button(title, action: trailingAction)
                        .font(.footnote)
                        .foregroundStyle(Color.btPrimary)
                }
            }
        }
        .frame(height: 36)
    }
}

// MARK: - Small text pieces
struct PracticeTag: View {
    let text: String
    var body: some View {
        Text(text)
            .btFont(size: 10, weight: .semibold)
            .tracking(0.8)
            .foregroundStyle(Color.btPrimary)
    }
}

struct PracticeTagChip: View {
    let text: String
    var body: some View {
        Text(text)
            .btFont(size: 10, weight: .semibold)
            .tracking(0.6)
            .foregroundStyle(Color.btPrimary)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Color.btMint)
            .clipShape(Capsule())
    }
}

struct PracticeChip: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(Color.btPrimary)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(Color.btMint)
            .clipShape(Capsule())
    }
}

struct PracticeInfoCard: View {
    let title: String
    let text: String
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.headline)
                .foregroundStyle(Color.btPrimary)
            Text(text)
                .foregroundStyle(Color.btTextDark)
        }
        .practiceCard(Color.btMint)
    }
}

struct PracticeProgressBar: View {
    let fraction: Double
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.btTextMuted.opacity(0.15))
                Capsule()
                    .fill(Color.btPrimary)
                    .frame(width: geo.size.width * min(max(fraction, 0), 1))
            }
        }
        .frame(height: 4)
    }
}

// MARK: - Skill meter (Feature 7)

/// The player's skill score in the current subject: a 0–100 bar split into the
/// four level bands, with the levels outside the player's limits faded.
struct SkillMeter: View {
    @ObservedObject var engine: AdaptiveDifficultyEngine
    var compact = false

    private let levels: [Difficulty] = [.easy, .medium, .hard, .expert]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("\(engine.subject.rawValue) skill")
                    .font(compact ? .caption.weight(.semibold) : .subheadline.weight(.semibold))
                    .foregroundStyle(Color.btTextDark)
                Spacer()
                Text("\(Int(engine.rating.rounded())) · \(engine.current.title)")
                    .font(compact ? .caption.weight(.semibold) : .subheadline.weight(.semibold))
                    .foregroundStyle(Color.btPrimary)
                    .contentTransition(.numericText())
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    HStack(spacing: 2) {
                        ForEach(levels, id: \.rawValue) { level in
                            Rectangle()
                                .fill(Color.btTextMuted.opacity(inRange(level) ? 0.18 : 0.06))
                        }
                    }
                    .clipShape(Capsule())
                    Capsule()
                        .fill(Color.btPrimary)
                        .frame(width: geo.size.width * min(max(engine.rating / 100, 0.02), 1))
                }
            }
            .frame(height: 8)
            .animation(.easeOut(duration: 0.4), value: engine.rating)
            if !compact {
                HStack {
                    ForEach(levels, id: \.rawValue) { level in
                        Text(level.title)
                            .font(.caption2)
                            .foregroundStyle(level == engine.current ? Color.btPrimary : Color.btTextMuted)
                            .frame(maxWidth: .infinity)
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(engine.subject.rawValue) skill")
        .accessibilityValue("\(Int(engine.rating.rounded())) out of 100, \(engine.current.title) level")
    }

    private func inRange(_ level: Difficulty) -> Bool {
        level >= engine.floor && level <= engine.ceiling
    }
}

/// "Level up → Hard!" or "Easing off → Medium", shown after an answer moves the level.
struct LevelChangeBanner: View {
    let change: LevelChange

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: isUp ? "arrow.up.circle.fill" : "arrow.down.circle.fill")
                .font(.title3)
                .foregroundStyle(isUp ? Color.btPrimary : Color.bpLavenderText)
            VStack(alignment: .leading, spacing: 2) {
                Text(isUp ? "Level up → \(level.title)!" : "Easing off → \(level.title)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.btTextDark)
                Text(isUp ? "You beat the prediction, so the next questions get harder."
                          : "The next questions are a little easier while you build up.")
                    .font(.caption)
                    .foregroundStyle(Color.btTextMuted)
            }
            Spacer(minLength: 0)
        }
        .practiceCard(isUp ? Color.btMint : Color.bpLavender, radius: 16)
        .accessibilityElement(children: .combine)
    }

    private var isUp: Bool { if case .up = change { return true } else { return false } }
    private var level: Difficulty {
        switch change {
        case .up(let level), .down(let level): return level
        }
    }
}

// MARK: - Answer option card
struct PracticeOptionCard: View {
    enum Look { case normal, selected, correct, wrong }

    let letter: String
    let text: String
    var look: Look = .normal

    var body: some View {
        HStack(spacing: 12) {
            if look == .normal {
                Text(letter)
                    .font(.footnote)
                    .foregroundStyle(Color.btTextMuted)
                    .frame(width: 24)
            } else {
                Text(letter)
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(badgeText)
                    .frame(width: 24, height: 24)
                    .background(badgeFill)
                    .clipShape(RoundedRectangle(cornerRadius: 7))
            }
            Text(text)
                .font(.subheadline)
                .foregroundStyle(Color.btTextDark)
                .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(fill)
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(border, lineWidth: look == .normal ? 1 : 1.5)
        )
        .contentShape(RoundedRectangle(cornerRadius: 14))
    }

    private var fill: Color {
        look == .correct ? Color.btMint : Color.btSurface
    }

    private var border: Color {
        switch look {
        case .normal: return Color.btTextMuted.opacity(0.15)
        case .selected, .correct: return Color.btPrimary
        case .wrong: return Color.bpRoseText
        }
    }

    private var badgeFill: Color {
        switch look {
        case .selected: return Color.btMint
        case .correct: return Color.btPrimary
        case .wrong: return Color.bpRoseText
        case .normal: return Color.clear
        }
    }

    private var badgeText: Color {
        look == .selected ? Color.btPrimary : Color.white
    }
}

// MARK: - Buttons
struct BPPrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.white)
            .padding(.vertical, 15)
            .frame(maxWidth: .infinity)
            .background(Capsule().fill(LinearGradient.btButton))
            .shadow(color: Color.btButtonStart.opacity(0.35), radius: 10, y: 6)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
    }
}

struct BPSecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Color.btPrimary)
            .padding(.vertical, 15)
            .frame(maxWidth: .infinity)
            .background(Capsule().fill(Color.btSurface))
            .overlay(Capsule().stroke(Color.btHairline, lineWidth: 1))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}
