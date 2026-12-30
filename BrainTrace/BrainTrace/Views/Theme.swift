//
//  Theme.swift
//  BrainTrace
//
//  Shared visual language for Brain Trace: colors, backgrounds,
//  card styles and button styles.
//  Light mode = "Sand & sea", Dark mode = "Deep ocean" (chosen from the style samples).
//

import SwiftUI

// MARK: - Appearance (Settings → Appearance)

/// Light or Dark inside the app. Until the player picks one (stored value is empty),
/// the app follows the phone.
enum AppAppearance: String, CaseIterable, Identifiable {
    case light, dark

    static let storageKey = "settings.appearance"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .light: "Light"
        case .dark: "Dark"
        }
    }

    var colorScheme: ColorScheme { self == .dark ? .dark : .light }

    /// The scheme to force for a stored value ("" = not chosen yet → follow the phone).
    static func colorScheme(for stored: String) -> ColorScheme? {
        AppAppearance(rawValue: stored)?.colorScheme
    }
}

// MARK: - Brand colors
//
// "Sand & sea" in Light mode and "Deep ocean" in Dark mode.
// Every colour below switches by itself when the phone changes appearance,
// so screens only ever use these names (never .white / .black for surfaces).

extension Color {
    /// A colour with one value for Light mode and another for Dark mode.
    init(light: Color, dark: Color) {
        self.init(UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(dark) : UIColor(light)
        })
    }

    /// Sea teal used for buttons, icons, links and selected states.
    static let btPrimary = Color(light: Color(red: 0.05, green: 0.55, blue: 0.62),
                                 dark: Color(red: 0.13, green: 0.68, blue: 0.76))

    /// Deep sea used for dark hero cards (always with white text).
    static let btPrimaryDark = Color(light: Color(red: 0.05, green: 0.40, blue: 0.55),
                                     dark: Color(red: 0.06, green: 0.30, blue: 0.45))

    /// Soft sea tint used behind icons, chips and light info cards.
    static let btCardTint = Color(light: Color(red: 0.87, green: 0.94, blue: 0.93),
                                  dark: Color(red: 0.10, green: 0.23, blue: 0.31))

    /// Page background, top and bottom (sand, or the deep ocean at night).
    static let btBgTop = Color(light: Color(red: 0.99, green: 0.96, blue: 0.90),
                               dark: Color(red: 0.05, green: 0.12, blue: 0.21))
    static let btBgBottom = Color(light: Color(red: 0.98, green: 0.94, blue: 0.86),
                                  dark: Color(red: 0.04, green: 0.10, blue: 0.18))

    /// Cards, rows, fields and sheets.
    static let btSurface = Color(light: Color(red: 1.00, green: 0.99, blue: 0.96),
                                 dark: Color(red: 0.08, green: 0.17, blue: 0.27))

    /// Headings and body text.
    static let btInk = Color(light: Color(red: 0.30, green: 0.22, blue: 0.14),
                             dark: Color(red: 0.94, green: 0.97, blue: 0.99))

    /// Captions and footnotes.
    static let btMuted = Color(light: Color(red: 0.48, green: 0.41, blue: 0.33),
                               dark: Color(red: 0.62, green: 0.70, blue: 0.77))

    /// Warm coral: trophies, streaks and the second accent.
    static let btWarm = Color(light: Color(red: 0.93, green: 0.52, blue: 0.28),
                              dark: Color(red: 1.00, green: 0.58, blue: 0.46))
    /// Coral text on a coral tint (darker in Light mode so it stays readable).
    static let btWarmText = Color(light: Color(red: 0.70, green: 0.34, blue: 0.13),
                                  dark: Color(red: 1.00, green: 0.68, blue: 0.56))
    static let btWarmTint = Color(light: Color(red: 0.99, green: 0.90, blue: 0.82),
                                  dark: Color(red: 0.27, green: 0.19, blue: 0.21))

    /// Wrong answers and errors.
    static let btDanger = Color(light: Color(red: 0.78, green: 0.27, blue: 0.24),
                                dark: Color(red: 1.00, green: 0.47, blue: 0.43))
    static let btDangerTint = Color(light: Color(red: 0.98, green: 0.88, blue: 0.85),
                                    dark: Color(red: 0.30, green: 0.14, blue: 0.17))

    /// Thin outlines and card shadows.
    static let btHairline = Color(light: Color(red: 0.30, green: 0.22, blue: 0.14).opacity(0.10),
                                  dark: Color.white.opacity(0.08))
    static let btShadow = Color(light: Color(red: 0.35, green: 0.25, blue: 0.10).opacity(0.10),
                                dark: Color.black.opacity(0.35))

    /// Header gradient (top-leading → bottom-trailing).
    static let btHeroStart = Color(light: Color(red: 0.10, green: 0.70, blue: 0.75),
                                   dark: Color(red: 0.08, green: 0.55, blue: 0.70))
    static let btHeroEnd = Color(light: Color(red: 0.05, green: 0.40, blue: 0.55),
                                 dark: Color(red: 0.03, green: 0.18, blue: 0.35))

    /// Main button gradient (leading → trailing).
    static let btButtonStart = Color(light: Color(red: 0.10, green: 0.70, blue: 0.75),
                                     dark: Color(red: 0.15, green: 0.78, blue: 0.84))
    static let btButtonEnd = Color(light: Color(red: 0.05, green: 0.42, blue: 0.58),
                                   dark: Color(red: 0.05, green: 0.48, blue: 0.68))
}

extension LinearGradient {
    /// Main button fill.
    @MainActor static var btButton: LinearGradient {
        LinearGradient(colors: [.btButtonStart, .btButtonEnd], startPoint: .leading, endPoint: .trailing)
    }
    /// Header fill.
    @MainActor static var btHero: LinearGradient {
        LinearGradient(colors: [.btHeroStart, .btHeroEnd], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

extension View {
    /// The soft shadow under cards.
    func btSoftShadow(radius: CGFloat = 10, y: CGFloat = 4) -> some View {
        shadow(color: .btShadow, radius: radius, y: y)
    }
}

// MARK: - Forms and lists

extension View {
    /// Forms and grouped lists on the page colour.
    /// Give each Section `.listRowBackground(Color.btSurface)` for card-coloured rows.
    func btListStyle() -> some View {
        self
            .scrollContentBackground(.hidden)
            .background(BrainTraceBackground())
            .tint(Color.btPrimary)
    }
}

// MARK: - Page background

/// Sand (Light) or deep ocean (Dark), used behind every screen.
struct BrainTraceBackground: View {
    var body: some View {
        LinearGradient(
            colors: [Color.btBgTop, Color.btBgBottom],
            startPoint: .top,
            endPoint: .bottom
        )
        .ignoresSafeArea()
    }
}

// MARK: - Header

/// The wavy bottom edge of the header; filled with the page colour.
struct BTWaveEdge: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width, h = rect.height
        var path = Path()
        path.move(to: CGPoint(x: 0, y: h))
        path.addLine(to: CGPoint(x: 0, y: h * 0.5))
        for x in stride(from: 0, through: w, by: 4) {
            path.addLine(to: CGPoint(x: x, y: h * 0.5 + sin(x / w * .pi * 3) * h * 0.28))
        }
        path.addLine(to: CGPoint(x: w, y: h))
        path.closeSubpath()
        return path
    }
}

/// Sea-coloured header with bubbles and a wave at the bottom.
/// Put it at the top of a ScrollView that ignores the top safe area.
/// Content below can overlap it with a negative top padding.
struct BTHeroHeader<Content: View>: View {
    var bottomSpace: CGFloat = 110
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .foregroundStyle(.white)
            .frame(maxWidth: 720, alignment: .leading) // lines up with the content column on iPad
            .padding(.horizontal, 20)
            .padding(.top, 62)
            .padding(.bottom, bottomSpace)
            .frame(maxWidth: .infinity)
            .background {
                ZStack {
                    LinearGradient.btHero
                    BTBubbles()
                }
            }
            .overlay(alignment: .bottom) {
                ZStack(alignment: .bottom) {
                    BTWaveEdge().fill(Color.btBgTop.opacity(0.3)).frame(height: 76).offset(y: -8)
                    BTWaveEdge().fill(Color.btBgTop).frame(height: 64)
                }
                .accessibilityHidden(true)
            }
    }
}

/// A few faint rings on the right of the header (decoration only).
struct BTBubbles: View {
    var body: some View {
        let rings: [(x: CGFloat, y: CGFloat, size: CGFloat)] = [
            (150, 40, 64), (95, 80, 24), (-150, 90, 14), (165, -70, 22), (40, -95, 12)
        ]
        ZStack {
            ForEach(rings.indices, id: \.self) { i in
                Circle()
                    .stroke(Color.white.opacity(0.16), lineWidth: 3)
                    .frame(width: rings[i].size, height: rings[i].size)
                    .offset(x: rings[i].x, y: rings[i].y)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Sea header for the main tab screens: app name, an optional eyebrow,
/// a big title and a line under it. Use inside a ScrollView that ignores
/// the top safe area, with the navigation bar hidden.
struct BTPageHeader<Trailing: View>: View {
    var eyebrow: String? = nil
    let title: String
    var subtitle: String? = nil
    var onBack: (() -> Void)? = nil
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        BTHeroHeader(bottomSpace: 64) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    if let onBack {
                        Button(action: onBack) {
                            Image(systemName: "chevron.left")
                                .font(.headline)
                                .frame(width: 36, height: 36)
                                .background(.white.opacity(0.18), in: Circle())
                        }
                        .accessibilityLabel("Back")
                    }
                    Label("Brain Trace", systemImage: "brain.head.profile")
                        .font(.caption.weight(.heavy))
                        .textCase(.uppercase)
                        .tracking(1.2)
                        .opacity(0.85)
                    Spacer()
                    trailing()
                }
                .frame(minHeight: 36)
                VStack(alignment: .leading, spacing: 6) {
                    if let eyebrow {
                        Text(eyebrow)
                            .font(.caption.weight(.bold))
                            .tracking(1.2)
                            .opacity(0.8)
                    }
                    Text(title)
                        .font(.largeTitle.weight(.bold))
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    if let subtitle {
                        Text(subtitle)
                            .font(.subheadline)
                            .opacity(0.85)
                    }
                }
            }
        }
    }
}

extension BTPageHeader where Trailing == EmptyView {
    init(eyebrow: String? = nil, title: String, subtitle: String? = nil, onBack: (() -> Void)? = nil) {
        self.init(eyebrow: eyebrow, title: title, subtitle: subtitle, onBack: onBack) { EmptyView() }
    }
}

/// Small see-through pill button for the sea header (e.g. "Settings").
struct BTHeaderButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(.white.opacity(configuration.isPressed ? 0.28 : 0.18), in: Capsule())
    }
}

extension View {
    /// Sea-gradient card with white text, for the big card at the top of a screen.
    func btHeroCard(radius: CGFloat = 20, padding: CGFloat = 16) -> some View {
        self
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(padding)
            .background {
                ZStack(alignment: .topTrailing) {
                    LinearGradient.btHero
                    Circle()
                        .stroke(Color.white.opacity(0.14), lineWidth: 3)
                        .frame(width: 70, height: 70)
                        .offset(x: 22, y: -18)
                    Circle()
                        .stroke(Color.white.opacity(0.12), lineWidth: 2)
                        .frame(width: 22, height: 22)
                        .offset(x: -48, y: 22)
                }
                .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
                .shadow(color: Color.btHeroEnd.opacity(0.3), radius: 12, y: 6)
                .accessibilityHidden(true)
            }
    }
}

/// White circle icon with a small sea-coloured symbol, used in headers.
struct BTHeroBadge: View {
    let systemImage: String
    var body: some View {
        Image(systemName: systemImage)
            .font(.title3.weight(.semibold))
            .foregroundStyle(Color.btHeroEnd)
            .frame(width: 44, height: 44)
            .background(Circle().fill(.white))
            .accessibilityHidden(true)
    }
}

// MARK: - Card style

/// Soft tinted card used for info boxes and grouped rows.
struct BTCard<Content: View>: View {
    var tint: Color = .btCardTint
    var corner: CGFloat = 20
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .fill(tint)
            )
    }
}

// MARK: - Button styles

/// Primary button: sea-gradient capsule with a white label and a soft glow.
struct BTPrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 15)
            .background(Capsule().fill(LinearGradient.btButton))
            .shadow(color: Color.btButtonStart.opacity(isEnabled ? 0.35 : 0), radius: 10, y: 6)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .opacity(configuration.isPressed ? 0.9 : 1.0)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

/// Secondary button: card-coloured capsule with a sea label.
struct BTSecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(Color.btPrimary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 15)
            .background(Capsule().fill(Color.btSurface))
            .overlay(Capsule().stroke(Color.btHairline, lineWidth: 1))
            .btSoftShadow(radius: 6, y: 3)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1.0)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

// MARK: - Text field style

struct BTTextFieldBackground: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.btSurface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.btHairline, lineWidth: 1)
            )
    }
}

extension View {
    /// Card-coloured rounded box behind text fields.
    func btTextFieldStyle() -> some View { modifier(BTTextFieldBackground()) }
}

// MARK: - Password field

/// Password box with an eye button to show or hide what was typed.
struct BTPasswordField: View {
    let placeholder: String
    @Binding var text: String

    /// Lets the screen put the cursor here, e.g. when Return is pressed in the email field.
    /// `.submitLabel` and `.onSubmit` set on this view reach the inner fields as usual.
    @Binding var isFocused: Bool

    @State private var isVisible = false
    @FocusState private var focus: Field?
    private enum Field { case hidden, shown }

    init(_ placeholder: String, text: Binding<String>, isFocused: Binding<Bool> = .constant(false)) {
        self.placeholder = placeholder
        _text = text
        _isFocused = isFocused
    }

    var body: some View {
        HStack(spacing: 8) {
            ZStack {
                // Both fields stay in place so switching keeps the keyboard open.
                SecureField(placeholder, text: $text)
                    .focused($focus, equals: .hidden)
                    .opacity(isVisible ? 0 : 1)
                TextField(placeholder, text: $text)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($focus, equals: .shown)
                    .opacity(isVisible ? 1 : 0)
            }

            Button {
                let wasEditing = focus != nil
                isVisible.toggle()
                if wasEditing { focus = isVisible ? .shown : .hidden }
            } label: {
                Image(systemName: isVisible ? "eye.slash" : "eye")
                    .contentTransition(.symbolEffect(.replace))   // animated eye swap
                    .foregroundStyle(Color.btMuted)
                    .frame(width: 28, height: 20)
                    .contentShape(Rectangle().inset(by: -10))   // bigger tap area, same height
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isVisible ? "Hide password" : "Show password")
        }
        .btTextFieldStyle()
        .onChange(of: isFocused) {
            if isFocused, focus == nil { focus = isVisible ? .shown : .hidden }
        }
        .onChange(of: focus) {
            if isFocused != (focus != nil) { isFocused = focus != nil }
        }
    }
}

// MARK: - Animations

/// Fades a view in and slides it up slightly when the page first appears.
/// Use increasing `delay`s on a page's sections for a gentle staggered entrance.
struct BTAppear: ViewModifier {
    let delay: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isShown = false

    func body(content: Content) -> some View {
        content
            .opacity(isShown ? 1 : 0)
            .offset(y: isShown || reduceMotion ? 0 : 12)
            .onAppear {
                withAnimation(.easeOut(duration: 0.45).delay(delay)) { isShown = true }
            }
    }
}

/// Horizontal shake, e.g. for a failed log in. Animate `shakes` upward by 1
/// to play one shake.
struct BTShakeEffect: GeometryEffect {
    var shakes: CGFloat
    var animatableData: CGFloat {
        get { shakes }
        set { shakes = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        // Three quick side-to-side moves per shake, ending back at 0.
        ProjectionTransform(CGAffineTransform(translationX: 8 * sin(shakes * .pi * 3), y: 0))
    }
}

/// Red error text that slides in under a field.
struct BTErrorText: View {
    let message: String
    var body: some View {
        Label(message, systemImage: "exclamationmark.circle")
            .font(.footnote)
            .foregroundStyle(Color.btDanger)
            .transition(.move(edge: .top).combined(with: .opacity))
    }
}

extension View {
    /// Staggered fade-and-rise entrance; see `BTAppear`.
    func btAppear(delay: Double = 0) -> some View { modifier(BTAppear(delay: delay)) }

    /// Shakes the view each time `trigger` increases.
    func btShake(_ trigger: Int) -> some View {
        modifier(BTShakeEffect(shakes: CGFloat(trigger)))
            .animation(.linear(duration: 0.4), value: trigger)
    }
}

// MARK: - Section eyebrow

/// Small uppercase caption used above headlines (e.g. "WELCOME BACK").
struct BTEyebrow: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.caption).bold()
            .tracking(1.2)
            .foregroundStyle(Color.btPrimary)
    }
}

// MARK: - Section title

/// Small uppercase label above a group of content (e.g. "QUICK ACTIONS").
struct BTSectionTitle: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.caption).bold()
            .tracking(1.0)
            .foregroundStyle(Color.btMuted)
    }
}

// MARK: - Action tile

/// Card tile with a round sea icon, used for shortcuts.
/// Wrap it in a Button / NavigationLink with `.buttonStyle(.plain)`.
struct BTActionTile: View {
    let icon: String
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: icon)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 34, height: 34)
                .background(Circle().fill(Color.btPrimary))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).bold()
                    .foregroundStyle(Color.btInk)
                Text(subtitle)
                    .font(.footnote)
                    .foregroundStyle(Color.btMuted)
                    .multilineTextAlignment(.leading)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color.btSurface)
                .btSoftShadow()
        )
    }
}

// MARK: - List row

/// One row in a grouped list: icon, title, subtitle and a chevron
/// (or a lock when `lockReason` is set).
struct BTListRow: View {
    let icon: String
    let title: String
    let subtitle: String
    var lockReason: String? = nil

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundStyle(Color.btPrimary)
                .frame(width: 36, height: 36)
                .background(Circle().fill(Color.btCardTint))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).bold()
                    .foregroundStyle(Color.btInk)
                Text(lockReason ?? subtitle)
                    .font(.footnote)
                    .foregroundStyle(Color.btMuted)
                    .multilineTextAlignment(.leading)
            }
            Spacer(minLength: 0)
            Image(systemName: lockReason == nil ? "chevron.right" : "lock")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.btMuted)
        }
        .contentShape(Rectangle())
        .opacity(lockReason == nil ? 1 : 0.55)
    }
}

/// Card that groups rows.
struct BTRowGroup<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            content()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color.btSurface)
                .btSoftShadow()
        )
    }
}

// MARK: - Dynamic Type

/// A system font that starts at `size` but grows/shrinks with the user's
/// Text Size setting (Dynamic Type), following the curve of the nearest text style.
private struct BTScaledFont: ViewModifier {
    @ScaledMetric private var size: CGFloat
    private let weight: Font.Weight
    private let design: Font.Design?

    init(size: CGFloat, weight: Font.Weight, design: Font.Design?) {
        _size = ScaledMetric(wrappedValue: size, relativeTo: BTScaledFont.textStyle(for: size))
        self.weight = weight
        self.design = design
    }

    func body(content: Content) -> some View {
        content.font(.system(size: size, weight: weight, design: design))
    }

    /// Picks the text style whose default size is closest, so scaling feels natural.
    private static func textStyle(for size: CGFloat) -> Font.TextStyle {
        switch size {
        case ..<12: return .caption2
        case ..<13: return .caption
        case ..<14: return .footnote
        case ..<16: return .subheadline
        case ..<17: return .callout
        case ..<20: return .body
        case ..<22: return .title3
        case ..<28: return .title2
        case ..<34: return .title
        default: return .largeTitle
        }
    }
}

extension View {
    /// Use instead of `.font(.system(size:))` so text respects Dynamic Type.
    func btFont(size: CGFloat, weight: Font.Weight = .regular, design: Font.Design? = nil) -> some View {
        modifier(BTScaledFont(size: size, weight: weight, design: design))
    }
}

// MARK: - iPad readable width

extension View {
    /// Keeps a screen's content column at a comfortable reading width on iPad
    /// and centres it. On iPhone the screen is narrower than this, so nothing changes.
    func btReadableWidth(_ maxWidth: CGFloat = 720) -> some View {
        frame(maxWidth: maxWidth)
            .frame(maxWidth: .infinity)
    }
}
