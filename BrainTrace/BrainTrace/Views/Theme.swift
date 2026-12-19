//
//  Theme.swift
//  BrainTrace
//
//  Shared visual language for Brain Trace: colors, backgrounds,
//  card styles, and button styles that match the Figma prototype.
//

import SwiftUI

// MARK: - Brand colors

extension Color {
    /// Deep forest green used for primary buttons, accents and headings.
    static let btPrimary = Color(red: 0.18, green: 0.37, blue: 0.34)   // ~#2E5F55

    /// Darker green used for the hero info card on Log in.
    static let btPrimaryDark = Color(red: 0.11, green: 0.22, blue: 0.21) // ~#1C3835

    /// Soft mint tint used for light info cards and tile fills.
    static let btCardTint = Color(red: 0.88, green: 0.93, blue: 0.90)

    /// Very subtle top-of-screen mint used in the page background gradient.
    static let btBgTop = Color(red: 0.90, green: 0.94, blue: 0.91)

    /// Bottom-of-screen cream used in the page background gradient.
    static let btBgBottom = Color(red: 0.99, green: 0.97, blue: 0.93)

    /// Secondary ink for body copy.
    static let btInk = Color(red: 0.10, green: 0.15, blue: 0.14)

    /// Muted text for captions and footnotes.
    static let btMuted = Color(red: 0.36, green: 0.42, blue: 0.40)
}

// MARK: - Page background

/// A soft mint → cream vertical gradient used behind every screen.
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

// MARK: - Card style

/// Soft tinted card used for info boxes and grouped rows.
struct BTCard<Content: View>: View {
    var tint: Color = .btCardTint
    var corner: CGFloat = 16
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

/// Primary filled button: dark green pill with white label.
struct BTPrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.btPrimary)
            )
            .opacity(configuration.isPressed ? 0.85 : 1.0)
    }
}

/// Secondary outlined button: white pill with green label.
struct BTSecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(Color.btPrimary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.white)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.btPrimary.opacity(0.15), lineWidth: 1)
            )
            .opacity(configuration.isPressed ? 0.85 : 1.0)
    }
}

// MARK: - Text field style

struct BTTextFieldBackground: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.white)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Color.btPrimary.opacity(0.10), lineWidth: 1)
            )
    }
}

extension View {
    /// White rounded pill behind text fields, matching the prototype.
    func btTextFieldStyle() -> some View { modifier(BTTextFieldBackground()) }
}

// MARK: - Password field

/// Password box with an eye button to show or hide what was typed.
struct BTPasswordField: View {
    let placeholder: String
    @Binding var text: String

    @State private var isVisible = false
    @FocusState private var focus: Field?
    private enum Field { case hidden, shown }

    init(_ placeholder: String, text: Binding<String>) {
        self.placeholder = placeholder
        _text = text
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
            .foregroundStyle(.red)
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

/// White rounded tile with an icon, used for dashboard shortcuts.
/// Wrap it in a Button / NavigationLink with `.buttonStyle(.plain)`.
struct BTActionTile: View {
    let icon: String
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: icon)
                .foregroundStyle(Color.btPrimary)
                .frame(width: 34, height: 34)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.btCardTint)
                )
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
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.white)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.btPrimary.opacity(0.10), lineWidth: 1)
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
                .frame(width: 34, height: 34)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.btCardTint)
                )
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

/// White card that groups rows, with hairline dividers between them.
struct BTRowGroup<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            content()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.white)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.btPrimary.opacity(0.10), lineWidth: 1)
        )
    }
}
