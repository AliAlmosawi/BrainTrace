//
//  Theme.swift
//  BrainTrace
//
//  Shared visual language for Brain Trace: colors, backgrounds,
//  card styles and button styles.
//  Light mode = "Fresh mint", Dark mode = "Midnight blue" (colour choices F and B), on tiles.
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
// Every colour below switches by itself when the phone changes appearance,
// so screens only ever use these names (never .white / .black for surfaces).

extension Color {
    /// A colour with one value for Light mode and another for Dark mode.
    init(light: Color, dark: Color) {
        self.init(UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(dark) : UIColor(light)
        })
    }

    /// Accent for icons, links and selected states: deep green by day, yellow at night.
    static let btPrimary = Color(light: Color(hex: 0x17694F), dark: Color(hex: 0xFFC94D))

    /// Text and icons on top of `btPrimary`.
    static let btOnPrimary = Color(light: Color(hex: 0xFFFFFF), dark: Color(hex: 0x1B1410))

    /// Deep colour for hero cards (always with white text).
    static let btPrimaryDark = Color(light: Color(hex: 0x17594A), dark: Color(hex: 0x2A4380))

    /// Soft tint behind icons, chips and light info cards.
    static let btCardTint = Color(light: Color(hex: 0xD6F4E4), dark: Color(hex: 0x304B8C))

    /// Page background, top and bottom.
    static let btBgTop = Color(light: Color(hex: 0xF1FCF6), dark: Color(hex: 0x1A2A52))
    static let btBgBottom = Color(light: Color(hex: 0xE1F7EB), dark: Color(hex: 0x111C3A))

    /// Cards, rows, fields and sheets.
    static let btSurface = Color(light: Color(hex: 0xFFFFFF), dark: Color(hex: 0x24396E))

    /// The big tile at the top of a tab, with the mascot.
    static let btTile = Color(light: Color(hex: 0xB4EBCF), dark: Color(hex: 0x2F4A8A))

    /// Headings and body text.
    static let btInk = Color(light: Color(hex: 0x123D30), dark: Color(hex: 0xF3F6FF))

    /// Captions and footnotes.
    static let btMuted = Color(light: Color(hex: 0x476F60), dark: Color(hex: 0xB9C6E8))

    /// Trophies, streaks and the second accent.
    static let btWarm = Color(light: Color(hex: 0xC94F2B), dark: Color(hex: 0xFFAE57))

    /// Text on the warm tint.
    static let btWarmText = Color(light: Color(hex: 0x8F3A1C), dark: Color(hex: 0xFFD9A8))
    static let btWarmTint = Color(light: Color(hex: 0xFFE3D8), dark: Color(hex: 0x4A3F66))

    /// Wrong answers and errors.
    static let btDanger = Color(light: Color(hex: 0xB53227), dark: Color(hex: 0xFFA196))
    static let btDangerTint = Color(light: Color(hex: 0xFFE1DC), dark: Color(hex: 0x5C2B4A))

    /// Thin outlines and card shadows.
    static let btHairline = Color(light: Color(hex: 0x123D30).opacity(0.12), dark: Color(hex: 0xF3F6FF).opacity(0.12))
    static let btShadow = Color(light: Color(hex: 0x0B3D2C).opacity(0.1), dark: Color(hex: 0x000000).opacity(0.3))

    /// Hero card gradient (top-leading → bottom-trailing).
    static let btHeroStart = Color(light: Color(hex: 0x1F7A5E), dark: Color(hex: 0x3A5CAE))
    static let btHeroEnd = Color(light: Color(hex: 0x115040), dark: Color(hex: 0x213468))

    /// Lamplight behind the mascot.
    static let btLamp = Color(light: Color(hex: 0xF9FFD0).opacity(0.9), dark: Color(hex: 0xFFD98A).opacity(0.5))

    /// Main buttons and the Quick play tile, with their text.
    static let btAction = Color(light: Color(hex: 0xBFE95A), dark: Color(hex: 0xFFC94D))
    static let btActionInk = Color(light: Color(hex: 0x16301F), dark: Color(hex: 0x1B1410))

    /// The Create room and Join room tiles, with their text.
    static let btCreate = Color(light: Color(hex: 0xFF8C6E), dark: Color(hex: 0xCF4836))
    static let btCreateInk = Color(light: Color(hex: 0x2B120A), dark: Color(hex: 0xFFFFFF))
    static let btJoin = Color(light: Color(hex: 0x4CC3E6), dark: Color(hex: 0x3A9BD9))
    static let btJoinInk = Color(light: Color(hex: 0x08222C), dark: Color(hex: 0x0A1626))

    /// Second button.
    static let btButtonSoft = Color(light: Color(hex: 0x9BDFBE), dark: Color(hex: 0x4263B5))
    static let btButtonSoftInk = Color(light: Color(hex: 0x0F3D2E), dark: Color(hex: 0xFFFFFF))
}

extension LinearGradient {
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

/// Mint (Light) or midnight blue (Dark), used behind every screen.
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

/// The big rounded tile at the top of the main tab screens, with the mascot reading in lamplight.
/// Put it at the top of a ScrollView that ignores the top safe area. Keep text clear of the
/// mascot with `.padding(.trailing, …)`.
struct BTHeroHeader<Content: View>: View {
    var mascotWidth: CGFloat = 124
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .foregroundStyle(Color.btInk)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
            .background {
                // Overlays, so the glow and mascot never make the tile bigger than its text.
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(Color.btTile)
                    .overlay(alignment: .bottomTrailing) {
                        MascotGlow()
                            .frame(width: mascotWidth * 2, height: mascotWidth * 2)
                            .offset(x: mascotWidth * 0.45, y: mascotWidth * 0.55)
                    }
                    .overlay(alignment: .bottomTrailing) {
                        // The bottom of its book is hidden behind the tile's edge.
                        AnimatedMascot(width: mascotWidth)
                            .offset(x: -8, y: mascotWidth * 0.14)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            }
            .padding(.horizontal, 16)
            .btReadableWidth()
            .padding(.top, 62)
            .padding(.bottom, 16)
    }
}

/// Top tile for the main tab screens: app name, an optional eyebrow,
/// a big title and a line under it. Use inside a ScrollView that ignores
/// the top safe area, with the navigation bar hidden.
struct BTPageHeader<Trailing: View>: View {
    var eyebrow: String? = nil
    let title: String
    var subtitle: String? = nil
    var onBack: (() -> Void)? = nil
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        BTHeroHeader {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    if let onBack {
                        Button(action: onBack) {
                            Image(systemName: "chevron.left")
                                .font(.headline)
                                .frame(width: 44, height: 44)
                                .background(Color.btSurface.opacity(0.7), in: Circle())
                        }
                        .accessibilityLabel("Back")
                    }
                    Text("Brain Trace")
                        .font(.caption.weight(.heavy))
                        .textCase(.uppercase)
                        .tracking(1.2)
                        .opacity(0.75)
                    Spacer()
                    trailing()
                }
                .frame(minHeight: 36)
                VStack(alignment: .leading, spacing: 6) {
                    if let eyebrow {
                        Text(eyebrow)
                            .font(.caption.weight(.bold))
                            .tracking(1.2)
                            .opacity(0.75)
                    }
                    Text(title)
                        .font(.title.weight(.heavy))
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    if let subtitle {
                        Text(subtitle)
                            .font(.subheadline)
                            .opacity(0.8)
                    }
                }
                .frame(minHeight: 84, alignment: .topLeading)
                .padding(.trailing, 122)      // the mascot's place
            }
        }
    }
}

extension BTPageHeader where Trailing == EmptyView {
    init(eyebrow: String? = nil, title: String, subtitle: String? = nil, onBack: (() -> Void)? = nil) {
        self.init(eyebrow: eyebrow, title: title, subtitle: subtitle, onBack: onBack) { EmptyView() }
    }
}

extension View {
    /// Deep-coloured card with white text, for the big card at the top of a screen.
    func btHeroCard(radius: CGFloat = 26, padding: CGFloat = 16) -> some View {
        self
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(padding)
            .background {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(LinearGradient.btHero)
                    .accessibilityHidden(true)
            }
    }

    /// Colourful tile (Home). Fills the space it's given.
    func btTile(_ color: Color, ink: Color) -> some View {
        self
            .foregroundStyle(ink)
            .multilineTextAlignment(.leading)
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(RoundedRectangle(cornerRadius: 26, style: .continuous).fill(color).btSoftShadow(radius: 6, y: 3))
            .contentShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
    }
}

/// Tiles shrink a little while pressed.
struct BTTileButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.9 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

// MARK: - Card style

/// Soft tinted card used for info boxes and grouped rows.
struct BTCard<Content: View>: View {
    var tint: Color = .btCardTint
    var corner: CGFloat = 24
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

/// The look of every button: a flat capsule with a soft shadow.
/// The styles below use it; use `.btButtonFace(…)` for a label that only looks like a button.
struct BTButtonFace: ViewModifier {
    enum Kind {
        case primary        // lime by day, yellow at night
        case secondary      // quieter
        case destructive    // light red
    }

    let kind: Kind
    var isSmall = false
    var isPressed = false

    private var colors: (fill: Color, ink: Color) {
        switch kind {
        case .primary:     (.btAction, .btActionInk)
        case .secondary:   (.btButtonSoft, .btButtonSoftInk)
        case .destructive: (Color(red: 0.99, green: 0.84, blue: 0.81), Color(red: 0.60, green: 0.14, blue: 0.12))
        }
    }

    func body(content: Content) -> some View {
        content
            .foregroundStyle(colors.ink)
            .background {
                Capsule().fill(colors.fill)
                    .shadow(color: .btShadow, radius: isSmall ? 2 : 6, y: isSmall ? 1 : 3)
                    .accessibilityHidden(true)
            }
            .contentShape(Capsule())
            .scaleEffect(isPressed ? 0.98 : 1)
            .opacity(isPressed ? 0.88 : 1)
            .animation(.easeOut(duration: 0.15), value: isPressed)
    }
}

extension View {
    /// Makes a label look like one of the app's buttons.
    func btButtonFace(_ kind: BTButtonFace.Kind, isSmall: Bool = false, isPressed: Bool = false) -> some View {
        modifier(BTButtonFace(kind: kind, isSmall: isSmall, isPressed: isPressed))
    }
}

/// Primary button: the action colour with a dark label.
struct BTPrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline.weight(.bold))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 17)
            .padding(.horizontal, 12)
            .btButtonFace(.primary, isPressed: configuration.isPressed)
    }
}

/// Secondary button: quieter colour.
struct BTSecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline.weight(.bold))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .padding(.horizontal, 12)
            .btButtonFace(.secondary, isPressed: configuration.isPressed)
    }
}

/// For actions that end something for good, like cancelling a tournament.
struct BTDestructiveButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline.weight(.bold))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .padding(.horizontal, 12)
            .btButtonFace(.destructive, isPressed: configuration.isPressed)
    }
}

/// Small button that is only as wide as its label ("Settings", "Copy", "Add").
struct BTSmallButtonStyle: ButtonStyle {
    var kind: BTButtonFace.Kind = .secondary

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.bold))
            .padding(.horizontal, 16)
            .frame(minHeight: 44)
            .btButtonFace(kind, isSmall: true, isPressed: configuration.isPressed)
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

/// Card tile with a round icon, used for shortcuts.
/// Wrap it in a Button / NavigationLink with `.buttonStyle(.plain)`.
struct BTActionTile: View {
    let icon: String
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: icon)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(Color.btOnPrimary)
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
            RoundedRectangle(cornerRadius: 24, style: .continuous)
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
            RoundedRectangle(cornerRadius: 24, style: .continuous)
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
