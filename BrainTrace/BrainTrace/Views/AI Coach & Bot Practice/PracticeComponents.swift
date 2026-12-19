import SwiftUI

// MARK: - Extra colors from the Figma frames
extension Color {
    static let bpLavender     = Color(hex: 0xECE8F6)
    static let bpLavenderText = Color(hex: 0x5B4E8C)
    static let bpRose         = Color(hex: 0xF6E8E2)
    static let bpRoseText     = Color(hex: 0x8A5A44)
}

extension View {
    func practiceCard(_ color: Color = Color.white, radius: CGFloat = 16) -> some View {
        self
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            .background(color)
            .clipShape(RoundedRectangle(cornerRadius: radius))
    }
}

struct PracticeBackground: View {
    var body: some View {
        LinearGradient(colors: [Color(hex: 0xFBF7EE), Color(hex: 0xE9F1EC)],
                       startPoint: .topLeading,
                       endPoint: .bottomTrailing)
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
            .font(.system(size: 10, weight: .semibold))
            .tracking(0.8)
            .foregroundStyle(Color.btPrimary)
    }
}

struct PracticeTagChip: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.system(size: 10, weight: .semibold))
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
        look == .correct ? Color.btMint.opacity(0.6) : Color.white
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
            .background(Color.btPrimary.opacity(configuration.isPressed ? 0.8 : 1))
            .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}

struct BPSecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Color.btPrimary)
            .padding(.vertical, 15)
            .frame(maxWidth: .infinity)
            .background(Color.white.opacity(configuration.isPressed ? 0.6 : 0.9))
            .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}
