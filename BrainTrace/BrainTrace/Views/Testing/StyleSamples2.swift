//
//  StyleSamples2.swift
//  BrainTrace
//
//  TEMPORARY: more design directions to compare with Examples 1–6 (StyleSamples.swift).
//  Previews only, Debug builds only. Every style has the same content twice:
//    • Home      – greeting, streak/XP, Play, the four subjects, a live room
//    • Question  – question 3 of 5 just after a wrong answer (green = right, red = picked)
//  so the styles can be compared side by side.
//
//  Example 7  – Neon arcade (dark, glowing)
//  Example 8  – Soft clay (pastel, puffy shadows)
//  Example 9  – Liquid Glass (Apple's new glass material over colour)
//  Example 10 – Clean native (plain iOS, study-app calm)
//  Example 11 – Neo-brutalist (thick black outlines, loud colours)
//  Example 12 – Pixel retro (square, monospaced, 8-bit feel)
//  Example 13 – Notebook (lined paper, sticky notes)
//  Example 14 – Sunset bold (big gradient, huge numbers)
//  Example 15 – Island map (levels as a path of islands)
//  Example 16 – Space explorer (subjects as planets)
//  Example 17 – Bento grid (tiles of different sizes)
//  Example 18 – League night (competitive scoreboard)
//  Delete once the look is decided.
//

#if DEBUG
import SwiftUI

// MARK: - Shared sample content

struct DemoSubject: Identifiable {
    let name: String
    let icon: String
    let level: Int
    let progress: Double
    var id: String { name }
}

enum Demo {
    static let subjects = [
        DemoSubject(name: "Logic", icon: "puzzlepiece.fill", level: 3, progress: 0.6),
        DemoSubject(name: "Science", icon: "atom", level: 2, progress: 0.3),
        DemoSubject(name: "History", icon: "building.columns.fill", level: 1, progress: 0.8),
        DemoSubject(name: "Tech", icon: "cpu.fill", level: 2, progress: 0.45)
    ]
    static let question = "What number comes next?\n2, 6, 12, 20, …"
    static let options = ["28", "30", "32", "24"]
    static let correct = 1
    static let picked = 0
    static let explanation = "The gaps grow by 2 each time: +4, +6, +8, so next is +10."
}

func rgb(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r, green: g, blue: b) }

/// A simple progress bar used by most styles.
struct SampleBar: View {
    let value: Double
    var track: Color
    var fill: Color
    var height: CGFloat = 8
    var square = false

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: square ? 0 : height / 2).fill(track)
                RoundedRectangle(cornerRadius: square ? 0 : height / 2).fill(fill)
                    .frame(width: geo.size.width * value)
            }
        }
        .frame(height: height)
    }
}

/// Tiny label at the top of each sample so screenshots stay identifiable.
struct SampleTag: View {
    let text: String
    var color: Color
    var body: some View {
        Text(text.uppercased())
            .font(.system(.caption2, design: .rounded).weight(.heavy))
            .foregroundStyle(color.opacity(0.7))
    }
}

// MARK: - Theme used by every question screen

struct SampleTheme {
    var name: String
    var ink: Color
    var muted: Color
    var card: Color
    var border: Color = .clear
    var borderWidth: CGFloat = 0
    var radius: CGFloat = 18
    /// Hard (solid) shadow under cards, like a chunky block.
    var hardShadow: Color = .clear
    var shadowOffset = CGSize.zero
    /// Soft (blurred) shadow.
    var softShadow: Color = .clear
    var softRadius: CGFloat = 0
    var accent: Color
    var accentShadow: Color = .clear
    var onAccent: Color = .white
    var right: Color
    var wrong: Color
    var design: Font.Design = .rounded
    var weight: Font.Weight = .bold
    var uppercaseButtons = false
    var glass = false
    var dark = false

    func font(_ style: Font.TextStyle, _ weight: Font.Weight? = nil) -> Font {
        .system(style, design: design).weight(weight ?? self.weight)
    }
}

/// Card surface in a theme's style (solid, outlined, chunky or glass).
struct Surface: ViewModifier {
    let t: SampleTheme
    var fill: Color? = nil
    var stroke: Color? = nil
    var shadow: Color? = nil

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: t.radius, style: .continuous)
        if t.glass {
            content
                .glassEffect(fill.map { Glass.regular.tint($0) } ?? .regular, in: shape)
        } else {
            content
                .background(shape.fill(fill ?? t.card))
                .overlay(shape.stroke(stroke ?? t.border, lineWidth: t.borderWidth))
                .background(shape.fill(shadow ?? t.hardShadow)
                    .offset(x: t.shadowOffset.width, y: t.shadowOffset.height))
                .shadow(color: t.softShadow, radius: t.softRadius, y: t.softRadius / 2)
                .padding(.bottom, t.shadowOffset.height)
                .padding(.trailing, t.shadowOffset.width)
        }
    }
}

extension View {
    func surface(_ t: SampleTheme, fill: Color? = nil, stroke: Color? = nil, shadow: Color? = nil) -> some View {
        modifier(Surface(t: t, fill: fill, stroke: stroke, shadow: shadow))
    }
}

/// The same question screen, dressed in each theme.
struct QuizSample<Background: View>: View {
    let t: SampleTheme
    @ViewBuilder var background: () -> Background

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SampleTag(text: t.name + " · question", color: t.ink)
            HStack(spacing: 12) {
                Image(systemName: "xmark").font(t.font(.headline)).foregroundStyle(t.muted)
                SampleBar(value: 0.6, track: t.ink.opacity(0.12), fill: t.accent,
                          height: 12, square: t.radius < 4)
                Label("12", systemImage: "timer")
                    .font(t.font(.headline))
                    .foregroundStyle(t.accent)
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("Question 3 of 5")
                    .font(t.font(.caption, .heavy))
                    .textCase(.uppercase)
                    .foregroundStyle(t.muted)
                Text(Demo.question)
                    .font(t.font(.title2, .heavy))
                    .foregroundStyle(t.ink)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(18)
            .surface(t)

            VStack(spacing: 12) {
                ForEach(Demo.options.indices, id: \.self) { option($0) }
            }

            Spacer(minLength: 0)

            // Feedback after a wrong pick
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "xmark.circle.fill")
                    .font(.title2)
                    .foregroundStyle(t.wrong)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Not quite!").font(t.font(.headline, .heavy)).foregroundStyle(t.wrong)
                    Text(Demo.explanation).font(t.font(.subheadline, .medium)).foregroundStyle(t.ink)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            // Opaque tint so a hard shadow can't show through the box.
            .surface(t, fill: t.glass ? t.wrong.opacity(0.25) : t.card.mix(with: t.wrong, by: 0.15),
                     stroke: t.wrong.opacity(0.5))

            Text(t.uppercaseButtons ? "CONTINUE" : "Continue")
                .font(t.font(.headline, .heavy))
                .foregroundStyle(t.onAccent)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .surface(t, fill: t.accent, stroke: t.border, shadow: t.accentShadow)
        }
        .padding(20)
        .background { background().ignoresSafeArea() }
    }

    private func option(_ index: Int) -> some View {
        let isRight = index == Demo.correct
        let isPicked = index == Demo.picked
        let fill: Color? = isRight ? t.right : isPicked ? t.wrong : nil
        let text: Color = fill == nil ? t.ink : .white
        return HStack(spacing: 12) {
            Text(["A", "B", "C", "D"][index])
                .font(t.font(.subheadline, .heavy))
                .foregroundStyle(fill == nil ? t.accent : .white)
                .frame(width: 32, height: 32)
                .background(RoundedRectangle(cornerRadius: t.radius < 4 ? 0 : 10)
                    .fill((fill == nil ? t.accent : Color.white).opacity(0.18)))
            Text(Demo.options[index]).font(t.font(.title3, .heavy)).foregroundStyle(text)
            Spacer()
            if isRight { Image(systemName: "checkmark").font(t.font(.headline, .heavy)).foregroundStyle(.white) }
            if isPicked { Image(systemName: "xmark").font(t.font(.headline, .heavy)).foregroundStyle(.white) }
        }
        .padding(12)
        .surface(t, fill: fill)
    }
}

// MARK: - Example 7 · Neon arcade

private enum Neon {
    static let bg = rgb(0.05, 0.04, 0.12)
    static let panel = rgb(0.10, 0.09, 0.20)
    static let cyan = rgb(0.20, 0.95, 1.00)
    static let pink = rgb(1.00, 0.25, 0.70)
    static let lime = rgb(0.65, 1.00, 0.30)
    static let gold = rgb(1.00, 0.85, 0.25)
    static let colors = [cyan, pink, lime, gold]

    static let theme = SampleTheme(
        name: "Example 7 · Neon arcade", ink: .white, muted: .white.opacity(0.55),
        card: panel, border: cyan.opacity(0.5), borderWidth: 1.5, radius: 14,
        softShadow: cyan.opacity(0.35), softRadius: 10, accent: cyan, onAccent: bg,
        right: rgb(0.15, 0.80, 0.45), wrong: pink, uppercaseButtons: true, dark: true)
}

/// Faint grid like an arcade floor.
private struct NeonGrid: View {
    var body: some View {
        Canvas { context, size in
            var path = Path()
            stride(from: 0, through: size.width, by: 32).forEach { x in
                path.move(to: CGPoint(x: x, y: 0)); path.addLine(to: CGPoint(x: x, y: size.height))
            }
            stride(from: 0, through: size.height, by: 32).forEach { y in
                path.move(to: CGPoint(x: 0, y: y)); path.addLine(to: CGPoint(x: size.width, y: y))
            }
            context.stroke(path, with: .color(Neon.cyan.opacity(0.06)), lineWidth: 1)
        }
        .background(Neon.bg)
    }
}

private struct Example7: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                SampleTag(text: "Example 7 · Neon arcade", color: .white)
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("PLAYER 1").font(.system(.caption, design: .monospaced).weight(.bold))
                            .foregroundStyle(Neon.cyan)
                        Text("SAYED").font(.system(.title, design: .rounded).weight(.black)).foregroundStyle(.white)
                    }
                    Spacer()
                    score("STREAK", "04", Neon.pink)
                    score("XP", "0320", Neon.lime)
                }

                // Glowing play button
                VStack(spacing: 6) {
                    Text("▶ PLAY").font(.system(.largeTitle, design: .rounded).weight(.black))
                    Text("INSERT BRAIN TO START").font(.system(.caption, design: .monospaced).weight(.bold))
                        .opacity(0.8)
                }
                .foregroundStyle(Neon.bg)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)
                .background(RoundedRectangle(cornerRadius: 18)
                    .fill(LinearGradient(colors: [Neon.cyan, Neon.pink], startPoint: .leading, endPoint: .trailing)))
                .shadow(color: Neon.pink.opacity(0.6), radius: 18)

                Text("STAGES").font(.system(.headline, design: .monospaced).weight(.bold)).foregroundStyle(.white.opacity(0.6))
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 14) {
                    ForEach(Array(Demo.subjects.enumerated()), id: \.offset) { index, subject in
                        ring(subject, Neon.colors[index])
                    }
                }

                HStack(spacing: 12) {
                    Circle().fill(Neon.pink).frame(width: 10).shadow(color: Neon.pink, radius: 6)
                    VStack(alignment: .leading) {
                        Text("ALI'S ROOM").font(.system(.headline, design: .rounded).weight(.black)).foregroundStyle(.white)
                        Text("LOGIC · 3/4 PLAYERS").font(.system(.caption, design: .monospaced)).foregroundStyle(.white.opacity(0.6))
                    }
                    Spacer()
                    Text("JOIN").font(.system(.subheadline, design: .rounded).weight(.black)).foregroundStyle(Neon.pink)
                        .padding(.horizontal, 14).padding(.vertical, 8)
                        .overlay(Capsule().stroke(Neon.pink, lineWidth: 2))
                        .shadow(color: Neon.pink, radius: 6)
                }
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 14).fill(Neon.panel))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(Neon.pink.opacity(0.5), lineWidth: 1.5))
            }
            .padding(20)
        }
        .background(NeonGrid().ignoresSafeArea())
    }

    private func score(_ title: String, _ value: String, _ color: Color) -> some View {
        VStack(alignment: .trailing, spacing: 0) {
            Text(title).font(.system(.caption2, design: .monospaced).weight(.bold)).foregroundStyle(.white.opacity(0.5))
            Text(value).font(.system(.title2, design: .monospaced).weight(.black)).foregroundStyle(color)
                .shadow(color: color, radius: 6)
        }
        .padding(.leading, 14)
    }

    private func ring(_ subject: DemoSubject, _ color: Color) -> some View {
        VStack(spacing: 8) {
            ZStack {
                Circle().stroke(color.opacity(0.15), lineWidth: 7)
                Circle().trim(from: 0, to: subject.progress)
                    .stroke(color, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .shadow(color: color, radius: 6)
                Image(systemName: subject.icon).font(.title2.weight(.bold)).foregroundStyle(color)
            }
            .frame(width: 70, height: 70)
            Text(subject.name.uppercased()).font(.system(.subheadline, design: .rounded).weight(.black)).foregroundStyle(.white)
            Text("LV \(subject.level)").font(.system(.caption, design: .monospaced)).foregroundStyle(.white.opacity(0.6))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(RoundedRectangle(cornerRadius: 14).fill(Neon.panel))
    }
}

// MARK: - Example 8 · Soft clay

private enum Clay {
    static let bg = rgb(0.95, 0.93, 1.00)
    static let ink = rgb(0.25, 0.22, 0.40)
    static let lavender = rgb(0.72, 0.64, 1.00)
    static let mint = rgb(0.55, 0.88, 0.75)
    static let peach = rgb(1.00, 0.70, 0.58)
    static let sky = rgb(0.55, 0.78, 1.00)
    static let colors = [lavender, mint, peach, sky]

    static let theme = SampleTheme(
        name: "Example 8 · Soft clay", ink: ink, muted: ink.opacity(0.5), card: .white,
        radius: 26, softShadow: lavender.opacity(0.35), softRadius: 16,
        accent: rgb(0.55, 0.45, 0.95), right: rgb(0.35, 0.78, 0.60), wrong: rgb(0.98, 0.50, 0.50))
}

private struct ClayCard<Content: View>: View {
    var color: Color = .white
    @ViewBuilder var content: () -> Content
    var body: some View {
        VStack(alignment: .leading, spacing: 8) { content() }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .fill(color)
                    // Inner highlight + shade give the "puffy" clay look.
                    .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .stroke(.white.opacity(0.8), lineWidth: 2).blur(radius: 1).offset(x: -1, y: -1))
                    .shadow(color: Clay.lavender.opacity(0.35), radius: 16, y: 10)
            )
    }
}

/// Simple round buddy (placeholder for real mascot art).
private struct ClayBuddy: View {
    var body: some View {
        ZStack {
            Circle().fill(LinearGradient(colors: [Clay.peach, rgb(1, 0.55, 0.45)], startPoint: .top, endPoint: .bottom))
                .shadow(color: Clay.peach.opacity(0.6), radius: 10, y: 6)
            HStack(spacing: 12) {
                Capsule().fill(Clay.ink).frame(width: 7, height: 11)
                Capsule().fill(Clay.ink).frame(width: 7, height: 11)
            }
            .offset(y: -4)
            Circle().trim(from: 0.1, to: 0.4).stroke(Clay.ink, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .frame(width: 18, height: 18).offset(y: 5)
        }
        .frame(width: 60, height: 60)
    }
}

private struct Example8: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                SampleTag(text: "Example 8 · Soft clay", color: Clay.ink)
                HStack(spacing: 14) {
                    ClayBuddy()
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Hi Sayed!").font(.system(.title2, design: .rounded).weight(.heavy)).foregroundStyle(Clay.ink)
                        Text("Let's warm up your brain").font(.system(.subheadline, design: .rounded)).foregroundStyle(Clay.ink.opacity(0.6))
                    }
                }
                HStack(spacing: 12) {
                    pill("flame.fill", "4 days", Clay.peach)
                    pill("bolt.fill", "320 XP", Clay.lavender)
                }

                Text("Play now")
                    .font(.system(.title3, design: .rounded).weight(.heavy))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 20)
                    .background(Capsule().fill(LinearGradient(colors: [rgb(0.65, 0.55, 1), rgb(0.50, 0.40, 0.95)],
                                                              startPoint: .top, endPoint: .bottom)))
                    .shadow(color: Clay.lavender.opacity(0.8), radius: 14, y: 8)

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible())], spacing: 14) {
                    ForEach(Array(Demo.subjects.enumerated()), id: \.offset) { index, subject in
                        ClayCard(color: Clay.colors[index].opacity(0.35)) {
                            VStack(alignment: .leading, spacing: 10) {
                                Image(systemName: subject.icon).font(.title2.weight(.bold)).foregroundStyle(Clay.ink)
                                    .frame(width: 44, height: 44)
                                    .background(Circle().fill(.white.opacity(0.7)))
                                Text(subject.name).font(.system(.headline, design: .rounded).weight(.heavy)).foregroundStyle(Clay.ink)
                                SampleBar(value: subject.progress, track: .white.opacity(0.7), fill: Clay.ink.opacity(0.7))
                                Text("Level \(subject.level)").font(.system(.caption, design: .rounded).weight(.semibold)).foregroundStyle(Clay.ink.opacity(0.6))
                            }
                        }
                    }
                }

                ClayCard {
                    HStack {
                        VStack(alignment: .leading) {
                            Text("Ali's room").font(.system(.headline, design: .rounded).weight(.heavy)).foregroundStyle(Clay.ink)
                            Text("Logic · 3 of 4 joined").font(.system(.caption, design: .rounded)).foregroundStyle(Clay.ink.opacity(0.6))
                        }
                        Spacer()
                        Text("Join").font(.system(.subheadline, design: .rounded).weight(.heavy)).foregroundStyle(.white)
                            .padding(.horizontal, 18).padding(.vertical, 10)
                            .background(Capsule().fill(Clay.mint))
                    }
                }
            }
            .padding(20)
        }
        .background(Clay.bg.ignoresSafeArea())
    }

    private func pill(_ icon: String, _ text: String, _ color: Color) -> some View {
        Label(text, systemImage: icon)
            .font(.system(.subheadline, design: .rounded).weight(.bold))
            .foregroundStyle(Clay.ink)
            .padding(.horizontal, 14).padding(.vertical, 9)
            .background(Capsule().fill(.white).shadow(color: color.opacity(0.5), radius: 8, y: 4))
    }
}

// MARK: - Example 9 · Liquid Glass

private enum GlassStyle {
    static let theme = SampleTheme(
        name: "Example 9 · Liquid Glass", ink: .white, muted: .white.opacity(0.7), card: .clear,
        radius: 24, accent: rgb(1.0, 0.55, 0.15), right: rgb(0.20, 0.75, 0.45),
        wrong: rgb(0.95, 0.30, 0.35), glass: true, dark: true)
}

private struct GlassBackdrop: View {
    var body: some View {
        MeshGradient(width: 3, height: 3, points: [
            [0, 0], [0.5, 0], [1, 0],
            [0, 0.5], [0.6, 0.45], [1, 0.5],
            [0, 1], [0.5, 1], [1, 1]
        ], colors: [
            rgb(0.15, 0.30, 0.95), rgb(0.45, 0.25, 0.90), rgb(0.95, 0.35, 0.55),
            rgb(0.10, 0.55, 0.95), rgb(0.35, 0.30, 0.85), rgb(1.00, 0.55, 0.25),
            rgb(0.05, 0.25, 0.60), rgb(0.20, 0.45, 0.90), rgb(0.90, 0.40, 0.30)
        ])
    }
}

private struct Example9: View {
    var body: some View {
        ZStack(alignment: .bottom) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    SampleTag(text: "Example 9 · Liquid Glass", color: .white)
                    GlassEffectContainer(spacing: 12) {
                        HStack(spacing: 10) {
                            Text("SA").font(.headline.weight(.bold)).foregroundStyle(.white)
                                .frame(width: 44, height: 44).glassEffect()
                            Spacer()
                            Label("4", systemImage: "flame.fill").font(.headline).foregroundStyle(.white)
                                .padding(.horizontal, 14).padding(.vertical, 10).glassEffect()
                            Label("320", systemImage: "bolt.fill").font(.headline).foregroundStyle(.white)
                                .padding(.horizontal, 14).padding(.vertical, 10).glassEffect()
                        }
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Good evening, Sayed").font(.largeTitle.weight(.bold)).foregroundStyle(.white)
                        Text("Day 5 of your streak is waiting.").font(.headline).foregroundStyle(.white.opacity(0.8))
                    }

                    Button {} label: {
                        Label("Play", systemImage: "play.fill").font(.title3.weight(.bold))
                            .frame(maxWidth: .infinity).padding(.vertical, 8)
                    }
                    .buttonStyle(.glassProminent)
                    .tint(GlassStyle.theme.accent)

                    VStack(spacing: 0) {
                        ForEach(Demo.subjects) { subject in
                            HStack(spacing: 14) {
                                Image(systemName: subject.icon).font(.title3).frame(width: 30)
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack {
                                        Text(subject.name).font(.headline)
                                        Spacer()
                                        Text("Level \(subject.level)").font(.subheadline).opacity(0.75)
                                    }
                                    SampleBar(value: subject.progress, track: .white.opacity(0.2), fill: .white, height: 6)
                                }
                            }
                            .foregroundStyle(.white)
                            .padding(.vertical, 12)
                            if subject.id != Demo.subjects.last?.id { Divider().overlay(.white.opacity(0.25)) }
                        }
                    }
                    .padding(.horizontal, 18).padding(.vertical, 6)
                    .glassEffect(in: .rect(cornerRadius: 24))

                    HStack {
                        VStack(alignment: .leading) {
                            Text("Ali's room").font(.headline)
                            Text("Logic · 3/4 players").font(.subheadline).opacity(0.75)
                        }
                        Spacer()
                        Button("Join") {}.buttonStyle(.glass)
                    }
                    .foregroundStyle(.white)
                    .padding(16)
                    .glassEffect(in: .rect(cornerRadius: 24))
                }
                .padding(20)
                .padding(.bottom, 90)
            }

            // Floating glass tab bar
            GlassEffectContainer {
                HStack(spacing: 34) {
                    ForEach(["house.fill", "gamecontroller.fill", "trophy.fill", "person.fill"], id: \.self) { icon in
                        Image(systemName: icon).font(.title3)
                            .foregroundStyle(icon == "house.fill" ? .white : .white.opacity(0.6))
                    }
                }
                .padding(.horizontal, 28).padding(.vertical, 16)
                .glassEffect()
            }
            .padding(.bottom, 8)
        }
        .background(GlassBackdrop().ignoresSafeArea())
    }
}

// MARK: - Example 10 · Clean native

private enum Native {
    static let theme = SampleTheme(
        name: "Example 10 · Clean native", ink: .primary, muted: .secondary,
        card: Color(.secondarySystemGroupedBackground), radius: 14,
        accent: .indigo, right: .green, wrong: .red, design: .default, weight: .semibold)
}

private struct Example10: View {
    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 16) {
                        stat("4", "day streak", "flame.fill", .orange)
                        Divider()
                        stat("320", "XP", "bolt.fill", .indigo)
                        Divider()
                        stat("#12", "this month", "trophy.fill", .yellow)
                    }
                    .padding(.vertical, 6)
                    Button {} label: {
                        Label("Play a quick match", systemImage: "play.fill")
                            .font(.headline).foregroundStyle(.white)
                            .frame(maxWidth: .infinity).padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.indigo)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }

                Section("Your subjects") {
                    ForEach(Demo.subjects) { subject in
                        HStack(spacing: 14) {
                            Image(systemName: subject.icon).foregroundStyle(.indigo).frame(width: 28)
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text(subject.name)
                                    Spacer()
                                    Text("Level \(subject.level)").foregroundStyle(.secondary)
                                }
                                ProgressView(value: subject.progress).tint(.indigo)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }

                Section("Live rooms") {
                    LabeledContent {
                        Button("Join") {}.buttonStyle(.bordered)
                    } label: {
                        Text("Ali's room")
                        Text("Logic · 3 of 4 players")
                    }
                    Label("Create a room", systemImage: "plus")
                    Label("Enter a code", systemImage: "number")
                }
            }
            .navigationTitle("Today")
            .safeAreaInset(edge: .top) {
                SampleTag(text: "Example 10 · Clean native", color: .primary).frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 20)
            }
        }
    }

    private func stat(_ value: String, _ title: String, _ icon: String, _ color: Color) -> some View {
        VStack(spacing: 2) {
            Image(systemName: icon).foregroundStyle(color)
            Text(value).font(.title3.weight(.semibold))
            Text(title).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Example 11 · Neo-brutalist

private enum Brutal {
    static let bg = rgb(1.00, 0.87, 0.30)
    static let ink = Color.black
    static let pink = rgb(1.00, 0.45, 0.70)
    static let blue = rgb(0.35, 0.55, 1.00)
    static let green = rgb(0.40, 0.90, 0.55)
    static let orange = rgb(1.00, 0.60, 0.25)
    static let colors = [pink, blue, green, orange]

    static let theme = SampleTheme(
        name: "Example 11 · Neo-brutalist", ink: .black, muted: .black.opacity(0.6), card: .white,
        border: .black, borderWidth: 3, radius: 8, hardShadow: .black, shadowOffset: CGSize(width: 5, height: 5),
        accent: blue, accentShadow: .black, onAccent: .black, right: rgb(0.20, 0.75, 0.40), wrong: rgb(0.95, 0.25, 0.30),
        design: .default, weight: .black, uppercaseButtons: true)
}

private struct BrutalBox<Content: View>: View {
    var color: Color = .white
    @ViewBuilder var content: () -> Content
    var body: some View {
        VStack(alignment: .leading, spacing: 8) { content() }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 8).fill(color))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(.black, lineWidth: 3))
            .background(RoundedRectangle(cornerRadius: 8).fill(.black).offset(x: 5, y: 5))
            .padding(.trailing, 5).padding(.bottom, 5)
    }
}

private struct Example11: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                SampleTag(text: "Example 11 · Neo-brutalist", color: .black)
                HStack(alignment: .top) {
                    Text("READY,\nSAYED?").font(.system(size: 44, weight: .black)).foregroundStyle(.black)
                        .lineSpacing(-6)
                    Spacer()
                    Text("🔥 4")
                        .font(.system(.title2, weight: .black))
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .background(Brutal.pink)
                        .overlay(Rectangle().stroke(.black, lineWidth: 3))
                        .rotationEffect(.degrees(6))
                }

                BrutalBox(color: Brutal.blue) {
                    HStack {
                        Text("PLAY NOW").font(.system(.title, weight: .black))
                        Spacer()
                        Image(systemName: "arrow.right").font(.system(.title, weight: .black))
                    }
                    .foregroundStyle(.black)
                    .padding(.vertical, 6)
                }

                BrutalBox {
                    HStack {
                        Text("320 XP").font(.system(.title3, weight: .black))
                        Spacer()
                        Text("LV 3 → 4").font(.system(.subheadline, weight: .heavy))
                    }
                    SampleBar(value: 0.64, track: .black.opacity(0.1), fill: .black, height: 14, square: true)
                        .overlay(Rectangle().stroke(.black, lineWidth: 2))
                }

                Text("SUBJECTS").font(.system(.headline, weight: .black))
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 16), GridItem(.flexible())], spacing: 16) {
                    ForEach(Array(Demo.subjects.enumerated()), id: \.offset) { index, subject in
                        BrutalBox(color: Brutal.colors[index]) {
                            Image(systemName: subject.icon).font(.system(.title, weight: .black))
                            Text(subject.name.uppercased()).font(.system(.headline, weight: .black))
                            Text("LV \(subject.level) · \(Int(subject.progress * 100))%").font(.system(.caption, weight: .bold))
                        }
                    }
                }
                .foregroundStyle(.black)

                BrutalBox {
                    HStack {
                        VStack(alignment: .leading) {
                            Text("ALI'S ROOM").font(.system(.headline, weight: .black))
                            Text("Logic · 3/4").font(.system(.caption, weight: .bold))
                        }
                        Spacer()
                        Text("JOIN").font(.system(.headline, weight: .black))
                            .padding(.horizontal, 14).padding(.vertical, 8)
                            .background(Brutal.green)
                            .overlay(Rectangle().stroke(.black, lineWidth: 3))
                    }
                }
            }
            .padding(20)
        }
        .background(Brutal.bg.ignoresSafeArea())
    }
}

// MARK: - Example 12 · Pixel retro

private enum Pixel {
    static let bg = rgb(0.98, 0.95, 0.85)
    static let ink = rgb(0.20, 0.14, 0.10)
    static let red = rgb(0.85, 0.25, 0.20)
    static let green = rgb(0.25, 0.60, 0.30)
    static let blue = rgb(0.20, 0.40, 0.75)
    static let gold = rgb(0.95, 0.70, 0.15)
    static let colors = [blue, green, red, gold]

    static let theme = SampleTheme(
        name: "Example 12 · Pixel retro", ink: ink, muted: ink.opacity(0.6), card: .white,
        border: ink, borderWidth: 4, radius: 0, hardShadow: ink, shadowOffset: CGSize(width: 4, height: 4),
        accent: blue, accentShadow: ink, right: green, wrong: red, design: .monospaced, weight: .bold,
        uppercaseButtons: true)

    static func font(_ style: Font.TextStyle) -> Font { .system(style, design: .monospaced).weight(.bold) }
}

private struct PixelBox<Content: View>: View {
    var color: Color = .white
    @ViewBuilder var content: () -> Content
    var body: some View {
        VStack(alignment: .leading, spacing: 8) { content() }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(color)
            .overlay(Rectangle().stroke(Pixel.ink, lineWidth: 4))
            .background(Pixel.ink.offset(x: 4, y: 4))
            .padding(.trailing, 4).padding(.bottom, 4)
    }
}

/// Progress drawn as blocks, like an old health bar.
private struct BlockBar: View {
    let value: Double
    var color: Color
    var blocks = 10
    var body: some View {
        HStack(spacing: 3) {
            ForEach(0..<blocks, id: \.self) { index in
                Rectangle().fill(Double(index) < value * Double(blocks) ? color : Pixel.ink.opacity(0.12))
                    .frame(height: 12)
            }
        }
    }
}

private struct Example12: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                SampleTag(text: "Example 12 · Pixel retro", color: Pixel.ink)
                HStack {
                    Text("SAYED  LV03").font(Pixel.font(.headline))
                    Spacer()
                    Text("♥♥♥").font(Pixel.font(.headline)).foregroundStyle(Pixel.red)
                    Text("★320").font(Pixel.font(.headline)).foregroundStyle(Pixel.gold)
                }
                .foregroundStyle(Pixel.ink)

                PixelBox(color: Pixel.ink) {
                    VStack(spacing: 8) {
                        Text("BRAIN TRACE").font(.system(.largeTitle, design: .monospaced).weight(.black)).foregroundStyle(Pixel.gold)
                        Text("> PRESS START <").font(Pixel.font(.headline)).foregroundStyle(.white)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                }

                Text("STREAK: 4 DAYS ▓▓▓▓░░░").font(Pixel.font(.subheadline)).foregroundStyle(Pixel.ink)

                Text("SELECT WORLD").font(Pixel.font(.headline)).foregroundStyle(Pixel.ink)
                ForEach(Array(Demo.subjects.enumerated()), id: \.offset) { index, subject in
                    PixelBox {
                        HStack(spacing: 12) {
                            Image(systemName: subject.icon).font(.title2.weight(.black)).foregroundStyle(.white)
                                .frame(width: 44, height: 44).background(Pixel.colors[index])
                            VStack(alignment: .leading, spacing: 6) {
                                Text("W\(index + 1) \(subject.name.uppercased())  LV\(subject.level)").font(Pixel.font(.subheadline))
                                BlockBar(value: subject.progress, color: Pixel.colors[index])
                            }
                        }
                        .foregroundStyle(Pixel.ink)
                    }
                }

                PixelBox(color: Pixel.gold) {
                    HStack {
                        Text("2P ROOM: ALI 3/4").font(Pixel.font(.subheadline))
                        Spacer()
                        Text("[JOIN]").font(Pixel.font(.headline))
                    }
                    .foregroundStyle(Pixel.ink)
                }
            }
            .padding(20)
        }
        .background(Pixel.bg.ignoresSafeArea())
    }
}

// MARK: - Example 13 · Notebook

private enum Notebook {
    static let paper = rgb(0.99, 0.98, 0.94)
    static let line = rgb(0.70, 0.82, 0.95)
    static let margin = rgb(0.95, 0.55, 0.55)
    static let ink = rgb(0.13, 0.20, 0.40)
    static let sticky = rgb(1.00, 0.92, 0.50)
    static let highlights = [rgb(1, 0.85, 0.3), rgb(0.55, 0.90, 0.60), rgb(1, 0.65, 0.75), rgb(0.60, 0.80, 1)]

    static let theme = SampleTheme(
        name: "Example 13 · Notebook", ink: ink, muted: ink.opacity(0.55), card: .white,
        border: ink.opacity(0.25), borderWidth: 1.5, radius: 4,
        softShadow: .black.opacity(0.12), softRadius: 4, accent: ink, right: rgb(0.20, 0.60, 0.35),
        wrong: rgb(0.85, 0.25, 0.25), design: .serif, weight: .semibold)

    static func font(_ style: Font.TextStyle, _ weight: Font.Weight = .semibold) -> Font {
        .system(style, design: .serif).weight(weight)
    }
}

private struct LinedPaper: View {
    var body: some View {
        Canvas { context, size in
            var lines = Path()
            stride(from: 40, through: size.height, by: 28).forEach { y in
                lines.move(to: CGPoint(x: 0, y: y)); lines.addLine(to: CGPoint(x: size.width, y: y))
            }
            context.stroke(lines, with: .color(Notebook.line), lineWidth: 1)
            var margin = Path()
            margin.move(to: CGPoint(x: 34, y: 0)); margin.addLine(to: CGPoint(x: 34, y: size.height))
            context.stroke(margin, with: .color(Notebook.margin), lineWidth: 1.5)
        }
        .background(Notebook.paper)
    }
}

private struct Example13: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                SampleTag(text: "Example 13 · Notebook", color: Notebook.ink)
                Text("Sayed's study notes").font(Notebook.font(.largeTitle, .bold)).italic()
                    .foregroundStyle(Notebook.ink)
                Text("Day 4 streak ✓   320 XP ✓   Level 3").font(Notebook.font(.headline))
                    .foregroundStyle(Notebook.ink.opacity(0.7))

                // Sticky note with tape
                VStack(alignment: .leading, spacing: 8) {
                    Text("Today's plan:").font(Notebook.font(.title3, .bold)).underline()
                    Text("☐ One quick match").font(Notebook.font(.headline))
                    Text("☐ Fix my weak spot: Science").font(Notebook.font(.headline))
                    Text("Start →").font(Notebook.font(.title2, .heavy)).italic().padding(.top, 4)
                }
                .foregroundStyle(Notebook.ink)
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Notebook.sticky.shadow(.drop(color: .black.opacity(0.15), radius: 6, y: 4)))
                .overlay(alignment: .top) {
                    Rectangle().fill(.white.opacity(0.6)).frame(width: 90, height: 24)
                        .rotationEffect(.degrees(-4)).offset(y: -12)
                }
                .rotationEffect(.degrees(-1.5))

                Text("Subjects").font(Notebook.font(.title2, .bold)).foregroundStyle(Notebook.ink)
                ForEach(Array(Demo.subjects.enumerated()), id: \.offset) { index, subject in
                    HStack {
                        Text(subject.name)
                            .font(Notebook.font(.title3, .bold))
                            .padding(.horizontal, 4)
                            .frame(width: 170, alignment: .leading)
                            .background(alignment: .bottomLeading) {
                                // Highlighter stroke: its length is the progress
                                Notebook.highlights[index].opacity(0.6)
                                    .frame(width: 170 * subject.progress, height: 14)
                            }
                        Spacer()
                        Text("lvl \(subject.level) · \(Int(subject.progress * 100))%").font(Notebook.font(.subheadline)).italic()
                    }
                    .foregroundStyle(Notebook.ink)
                }

                HStack {
                    Text("Ali's room — Logic, 3/4").font(Notebook.font(.headline))
                    Spacer()
                    Text("join").font(Notebook.font(.headline, .bold)).italic()
                        .padding(.horizontal, 12).padding(.vertical, 4)
                        .overlay(Capsule().stroke(Notebook.ink, lineWidth: 1.5))
                }
                .foregroundStyle(Notebook.ink)
            }
            .padding(.leading, 44).padding(.trailing, 20).padding(.vertical, 20)
        }
        .background(LinedPaper().ignoresSafeArea())
    }
}

// MARK: - Example 14 · Sunset bold

private enum Sunset {
    static let gradient = LinearGradient(colors: [rgb(1.0, 0.62, 0.25), rgb(0.98, 0.32, 0.45), rgb(0.48, 0.20, 0.70)],
                                         startPoint: .top, endPoint: .bottom)
    static let pink = rgb(0.95, 0.30, 0.45)

    static let theme = SampleTheme(
        name: "Example 14 · Sunset bold", ink: .white, muted: .white.opacity(0.75), card: .white.opacity(0.16),
        border: .white.opacity(0.35), borderWidth: 1, radius: 22, accent: .white, onAccent: pink,
        right: rgb(0.20, 0.75, 0.45), wrong: rgb(0.35, 0.10, 0.45), weight: .heavy, dark: true)
}

private struct Example14: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                SampleTag(text: "Example 14 · Sunset bold", color: .white)
                Text("Hey Sayed").font(.system(.title2, design: .rounded).weight(.bold)).foregroundStyle(.white.opacity(0.85))
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("4").font(.system(size: 110, weight: .black, design: .rounded))
                    VStack(alignment: .leading) {
                        Text("day").font(.system(.title, design: .rounded).weight(.heavy))
                        Text("streak 🔥").font(.system(.title, design: .rounded).weight(.heavy))
                    }
                }
                .foregroundStyle(.white)

                Text("Keep it alive")
                    .font(.system(.title3, design: .rounded).weight(.black))
                    .foregroundStyle(Sunset.pink)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 20)
                    .background(Capsule().fill(.white))
                    .shadow(color: .black.opacity(0.2), radius: 12, y: 8)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(Demo.subjects) { subject in
                            VStack(alignment: .leading, spacing: 30) {
                                Image(systemName: subject.icon).font(.title.weight(.bold))
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(subject.name).font(.system(.title3, design: .rounded).weight(.black))
                                    Text("Level \(subject.level)").font(.system(.subheadline, design: .rounded).weight(.semibold)).opacity(0.8)
                                    SampleBar(value: subject.progress, track: .white.opacity(0.25), fill: .white, height: 6)
                                }
                            }
                            .foregroundStyle(.white)
                            .padding(18)
                            .frame(width: 150, alignment: .leading)
                            .background(RoundedRectangle(cornerRadius: 22).fill(.white.opacity(0.16)))
                            .overlay(RoundedRectangle(cornerRadius: 22).stroke(.white.opacity(0.35), lineWidth: 1))
                        }
                    }
                }

                HStack {
                    VStack(alignment: .leading) {
                        Text("320").font(.system(size: 40, weight: .black, design: .rounded))
                        Text("XP this week").font(.system(.subheadline, design: .rounded).weight(.semibold)).opacity(0.8)
                    }
                    Spacer()
                    VStack(alignment: .trailing) {
                        Text("#12").font(.system(size: 40, weight: .black, design: .rounded))
                        Text("in rankings").font(.system(.subheadline, design: .rounded).weight(.semibold)).opacity(0.8)
                    }
                }
                .foregroundStyle(.white)
            }
            .padding(20)
        }
        .background(Sunset.gradient.ignoresSafeArea())
    }
}

// MARK: - Example 15 · Island map

private enum Island {
    static let sea = rgb(0.35, 0.75, 0.95)
    static let seaDeep = rgb(0.20, 0.55, 0.85)
    static let sand = rgb(1.00, 0.90, 0.62)
    static let grass = rgb(0.40, 0.80, 0.40)
    static let grassDark = rgb(0.25, 0.60, 0.28)
    static let ink = rgb(0.10, 0.25, 0.35)

    static let theme = SampleTheme(
        name: "Example 15 · Island map", ink: ink, muted: ink.opacity(0.6), card: sand,
        radius: 20, hardShadow: rgb(0.85, 0.72, 0.42), shadowOffset: CGSize(width: 0, height: 5),
        accent: grass, accentShadow: grassDark, right: grass, wrong: rgb(0.95, 0.40, 0.35), uppercaseButtons: true)
}

private struct Example15: View {
    private let steps: [(state: Int, title: String)] = [   // 0 done, 1 current, 2 locked
        (0, "1"), (0, "2"), (1, "3"), (2, "4"), (2, "★")
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                SampleTag(text: "Example 15 · Island map", color: Island.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                HStack {
                    Label("4", systemImage: "flame.fill").foregroundStyle(.orange)
                    Spacer()
                    Text("Logic Islands").font(.system(.title3, design: .rounded).weight(.black)).foregroundStyle(.white)
                    Spacer()
                    Label("320", systemImage: "bolt.fill").foregroundStyle(.yellow)
                }
                .font(.system(.headline, design: .rounded).weight(.heavy))

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(Demo.subjects) { subject in
                            Label(subject.name, systemImage: subject.icon)
                                .font(.system(.subheadline, design: .rounded).weight(.bold))
                                .foregroundStyle(subject.name == "Logic" ? Island.ink : .white)
                                .padding(.horizontal, 14).padding(.vertical, 8)
                                .background(Capsule().fill(subject.name == "Logic" ? Island.sand : .white.opacity(0.2)))
                        }
                    }
                }

                // Path of islands, zig-zagging down the sea
                VStack(spacing: 26) {
                    ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                        island(step.state, step.title)
                            .offset(x: [0, 70, 20, -60, 10][index])
                    }
                }
                .padding(.vertical, 10)

                HStack {
                    Image(systemName: "sailboat.fill").font(.title2).foregroundStyle(Island.ink)
                    VStack(alignment: .leading) {
                        Text("Ali's crew is sailing").font(.system(.headline, design: .rounded).weight(.heavy))
                        Text("Logic room · 3/4").font(.system(.caption, design: .rounded))
                    }
                    Spacer()
                    Text("JOIN").font(.system(.subheadline, design: .rounded).weight(.black)).foregroundStyle(.white)
                        .padding(.horizontal, 16).padding(.vertical, 9)
                        .background(Capsule().fill(Island.grass))
                        .background(Capsule().fill(Island.grassDark).offset(y: 3))
                }
                .foregroundStyle(Island.ink)
                .padding(14)
                .surface(Island.theme)
            }
            .padding(20)
        }
        .background(LinearGradient(colors: [Island.sea, Island.seaDeep], startPoint: .top, endPoint: .bottom).ignoresSafeArea())
    }

    private func island(_ state: Int, _ title: String) -> some View {
        let size: CGFloat = state == 1 ? 96 : 76
        return ZStack {
            Ellipse().fill(Island.sand).frame(width: size * 1.35, height: size * 0.75).offset(y: size * 0.22)
            Circle()
                .fill(state == 2 ? Color(white: 0.75) : Island.grass)
                .frame(width: size, height: size)
                .background(Circle().fill(state == 2 ? Color(white: 0.6) : Island.grassDark).offset(y: 6))
            if state == 0 {
                Image(systemName: "star.fill").font(.title.weight(.black)).foregroundStyle(.yellow)
            } else if state == 2 {
                Image(systemName: "lock.fill").font(.title2.weight(.black)).foregroundStyle(.white)
            } else {
                VStack(spacing: 0) {
                    Text("Level \(title)").font(.system(.headline, design: .rounded).weight(.black))
                    Text("START").font(.system(.caption, design: .rounded).weight(.black))
                }
                .foregroundStyle(.white)
            }
        }
        .overlay(alignment: .top) {
            if state == 1 {
                Text("You are here").font(.system(.caption, design: .rounded).weight(.heavy)).foregroundStyle(Island.ink)
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(Capsule().fill(.white))
                    .offset(y: -30)
            }
        }
    }
}

// MARK: - Example 16 · Space explorer

private enum Space {
    static let bg = LinearGradient(colors: [rgb(0.04, 0.03, 0.12), rgb(0.12, 0.06, 0.28)], startPoint: .top, endPoint: .bottom)
    static let panel = rgb(0.14, 0.11, 0.30)
    static let violet = rgb(0.60, 0.45, 1.00)
    static let planets: [[Color]] = [
        [rgb(0.55, 0.45, 1.0), rgb(0.30, 0.20, 0.80)],
        [rgb(0.30, 0.90, 0.80), rgb(0.10, 0.50, 0.60)],
        [rgb(1.0, 0.70, 0.40), rgb(0.80, 0.35, 0.25)],
        [rgb(1.0, 0.45, 0.70), rgb(0.60, 0.20, 0.55)]
    ]

    static let theme = SampleTheme(
        name: "Example 16 · Space explorer", ink: .white, muted: .white.opacity(0.6), card: panel,
        border: violet.opacity(0.35), borderWidth: 1, radius: 20, accent: violet,
        right: rgb(0.25, 0.85, 0.60), wrong: rgb(1.0, 0.40, 0.50), dark: true)
}

private struct Starfield: View {
    var body: some View {
        Canvas { context, size in
            var seed: UInt64 = 42
            func next() -> Double {
                seed = seed &* 6364136223846793005 &+ 1442695040888963407
                return Double(seed >> 33) / Double(1 << 31)
            }
            for _ in 0..<90 {
                let point = CGPoint(x: next() * size.width, y: next() * size.height)
                let radius = 0.5 + next() * 1.5
                context.fill(Path(ellipseIn: CGRect(x: point.x, y: point.y, width: radius, height: radius)),
                             with: .color(.white.opacity(0.3 + next() * 0.6)))
            }
        }
        .background(Space.bg)
    }
}

private struct Example16: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                SampleTag(text: "Example 16 · Space explorer", color: .white)
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Commander Sayed").font(.system(.title2, design: .rounded).weight(.heavy))
                        Text("Rank 3 explorer · 4-day mission").font(.system(.subheadline, design: .rounded)).opacity(0.7)
                    }
                    Spacer()
                    VStack(spacing: 4) {
                        Image(systemName: "fuelpump.fill").foregroundStyle(Space.violet)
                        Text("320").font(.system(.headline, design: .rounded).weight(.black))
                    }
                }
                .foregroundStyle(.white)

                // Planets on an orbit line
                ZStack {
                    Ellipse().stroke(.white.opacity(0.15), style: StrokeStyle(lineWidth: 1.5, dash: [5, 6]))
                        .frame(height: 170)
                    ForEach(Array(Demo.subjects.enumerated()), id: \.offset) { index, subject in
                        planet(subject, Space.planets[index], size: [70, 54, 46, 58][index])
                            .offset(x: [-110, -20, 70, 130][index], y: [10, -60, 55, -20][index])
                    }
                    Image(systemName: "airplane").rotationEffect(.degrees(-45))
                        .font(.title2).foregroundStyle(.white).offset(x: -150, y: -50)
                }
                .frame(height: 220)

                Text("Launch")
                    .font(.system(.title3, design: .rounded).weight(.black))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 18)
                    .background(Capsule().fill(LinearGradient(colors: [Space.violet, rgb(0.35, 0.25, 0.90)],
                                                              startPoint: .leading, endPoint: .trailing)))
                    .shadow(color: Space.violet.opacity(0.7), radius: 14)
                    .overlay(alignment: .leading) {
                        Image(systemName: "flame.fill").foregroundStyle(.orange).padding(.leading, 24)
                    }

                HStack(spacing: 12) {
                    Image(systemName: "dot.radiowaves.left.and.right").font(.title2).foregroundStyle(Space.violet)
                    VStack(alignment: .leading) {
                        Text("Signal from Ali's ship").font(.system(.headline, design: .rounded).weight(.heavy))
                        Text("Logic room · 3/4 crew").font(.system(.caption, design: .rounded)).opacity(0.7)
                    }
                    Spacer()
                    Text("Dock").font(.system(.subheadline, design: .rounded).weight(.black))
                        .padding(.horizontal, 16).padding(.vertical, 8)
                        .background(Capsule().stroke(Space.violet, lineWidth: 2))
                }
                .foregroundStyle(.white)
                .padding(16)
                .surface(Space.theme)
            }
            .padding(20)
        }
        .background(Starfield().ignoresSafeArea())
    }

    private func planet(_ subject: DemoSubject, _ colors: [Color], size: CGFloat) -> some View {
        VStack(spacing: 6) {
            ZStack {
                Circle().fill(RadialGradient(colors: colors, center: .topLeading, startRadius: 2, endRadius: size))
                    .frame(width: size, height: size)
                    .shadow(color: colors[0].opacity(0.6), radius: 10)
                Image(systemName: subject.icon).font(.system(size: size * 0.32, weight: .bold)).foregroundStyle(.white.opacity(0.9))
            }
            Text("\(subject.name) · \(subject.level)").font(.system(.caption, design: .rounded).weight(.bold)).foregroundStyle(.white)
        }
    }
}

// MARK: - Example 17 · Bento grid

private enum Bento {
    static let bg = rgb(0.95, 0.95, 0.96)
    static let ink = rgb(0.10, 0.10, 0.12)
    static let blue = rgb(0.18, 0.40, 1.00)
    static let orange = rgb(1.00, 0.50, 0.20)
    static let green = rgb(0.75, 0.95, 0.35)

    static let theme = SampleTheme(
        name: "Example 17 · Bento grid", ink: ink, muted: ink.opacity(0.5), card: .white, radius: 24,
        softShadow: .black.opacity(0.05), softRadius: 8, accent: blue, right: rgb(0.20, 0.70, 0.40),
        wrong: rgb(0.95, 0.30, 0.30), design: .default, weight: .bold)
}

private struct Tile<Content: View>: View {
    var color: Color = .white
    var height: CGFloat? = nil
    @ViewBuilder var content: () -> Content
    var body: some View {
        VStack(alignment: .leading, spacing: 8) { content() }
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: height, maxHeight: height, alignment: .topLeading)
            .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(color))
    }
}

private struct Example17: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                SampleTag(text: "Example 17 · Bento grid", color: Bento.ink)
                Text("Hi, Sayed").font(.largeTitle.weight(.bold)).foregroundStyle(Bento.ink)

                HStack(spacing: 12) {
                    Tile(color: Bento.blue, height: 212) {
                        VStack(alignment: .leading) {
                            Image(systemName: "play.fill").font(.title)
                            Spacer()
                            Text("Play").font(.largeTitle.weight(.heavy))
                            Text("Quick match · 3 min").font(.subheadline).opacity(0.8)
                        }
                        .foregroundStyle(.white)
                    }
                    VStack(spacing: 12) {
                        Tile(color: Bento.orange, height: 100) {
                            Image(systemName: "flame.fill").foregroundStyle(.white)
                            Text("4 days").font(.title2.weight(.heavy)).foregroundStyle(.white)
                        }
                        Tile(color: Bento.green, height: 100) {
                            Image(systemName: "bolt.fill")
                            Text("320 XP").font(.title2.weight(.heavy))
                        }
                        .foregroundStyle(Bento.ink)
                    }
                }

                Tile {
                    Text("Subjects").font(.headline).foregroundStyle(Bento.ink)
                    HStack(alignment: .bottom, spacing: 14) {
                        ForEach(Demo.subjects) { subject in
                            VStack(spacing: 6) {
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(subject.name == "Logic" ? Bento.blue : Bento.ink.opacity(0.12))
                                    .frame(height: 90 * subject.progress + 10)
                                Image(systemName: subject.icon).foregroundStyle(Bento.ink)
                                Text("Lv \(subject.level)").font(.caption.weight(.semibold)).foregroundStyle(Bento.muted)
                            }
                        }
                    }
                    .padding(.top, 8)
                }

                HStack(spacing: 12) {
                    Tile(height: 120) {
                        Text("#12").font(.title.weight(.heavy)).foregroundStyle(Bento.ink)
                        Text("this month").font(.subheadline).foregroundStyle(Bento.muted)
                        Spacer()
                        Label("Up 3", systemImage: "arrow.up.right").font(.caption.weight(.bold)).foregroundStyle(.green)
                    }
                    Tile(color: Bento.ink, height: 120) {
                        HStack { Circle().fill(.red).frame(width: 8); Text("Live").font(.caption.weight(.bold)) }
                        Text("Ali's room").font(.headline)
                        Spacer()
                        Text("Join · 3/4").font(.subheadline.weight(.bold)).foregroundStyle(Bento.green)
                    }
                    .foregroundStyle(.white)
                }
            }
            .padding(20)
        }
        .background(Bento.bg.ignoresSafeArea())
    }
}

private extension Bento {
    static let muted = ink.opacity(0.5)
}

// MARK: - Example 18 · League night

private enum League {
    static let bg = rgb(0.04, 0.10, 0.07)
    static let panel = rgb(0.08, 0.18, 0.12)
    static let lime = rgb(0.75, 1.00, 0.25)
    static let silver = rgb(0.80, 0.85, 0.90)

    static let theme = SampleTheme(
        name: "Example 18 · League night", ink: .white, muted: .white.opacity(0.55), card: panel,
        radius: 10, accent: lime, onAccent: bg, right: rgb(0.20, 0.75, 0.40), wrong: rgb(0.95, 0.30, 0.30),
        design: .default, weight: .heavy, uppercaseButtons: true, dark: true)

    static func font(_ style: Font.TextStyle, _ weight: Font.Weight = .black) -> Font {
        Font.system(style).weight(weight).width(.condensed)
    }
}

private struct Example18: View {
    private let table: [(rank: Int, name: String, points: Int, me: Bool)] = [
        (10, "Huzaifa", 355, false), (11, "Mujtaba", 340, false), (12, "Sayed", 320, true), (13, "Ali H.", 310, false)
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                SampleTag(text: "Example 18 · League night", color: .white)
                HStack {
                    Text("SILVER LEAGUE").font(League.font(.title)).foregroundStyle(League.silver)
                    Spacer()
                    Text("ENDS IN 3D").font(League.font(.caption)).foregroundStyle(League.lime)
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .overlay(Capsule().stroke(League.lime, lineWidth: 1.5))
                }

                // Versus card
                HStack {
                    player("SA", "SAYED", League.lime)
                    Spacer()
                    VStack(spacing: 2) {
                        Text("VS").font(League.font(.largeTitle)).foregroundStyle(.white)
                        Text("NEXT MATCH").font(League.font(.caption2, .bold)).foregroundStyle(.white.opacity(0.5))
                    }
                    Spacer()
                    player("AL", "ALI", .orange)
                }
                .padding(18)
                .background(RoundedRectangle(cornerRadius: 10).fill(League.panel))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(League.lime.opacity(0.3), lineWidth: 1))

                Text("KICK OFF")
                    .font(League.font(.title2))
                    .foregroundStyle(League.bg)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(RoundedRectangle(cornerRadius: 10).fill(League.lime))

                Text("TABLE").font(League.font(.headline)).foregroundStyle(.white.opacity(0.6))
                VStack(spacing: 0) {
                    ForEach(table, id: \.rank) { row in
                        HStack {
                            Text("\(row.rank)").font(League.font(.headline)).frame(width: 34, alignment: .leading)
                            Text(row.name.uppercased()).font(League.font(.headline, .heavy))
                            Spacer()
                            Text("\(row.points) PTS").font(League.font(.headline, .bold))
                        }
                        .foregroundStyle(row.me ? League.bg : .white)
                        .padding(.horizontal, 14).padding(.vertical, 12)
                        .background(row.me ? League.lime : .clear)
                    }
                }
                .background(RoundedRectangle(cornerRadius: 10).fill(League.panel))
                .clipShape(RoundedRectangle(cornerRadius: 10))

                Text("FORM").font(League.font(.headline)).foregroundStyle(.white.opacity(0.6))
                HStack(spacing: 8) {
                    ForEach(Array(["W", "W", "L", "W", "D"].enumerated()), id: \.offset) { _, result in
                        formBox(result)
                    }
                    Spacer()
                    Text("4 STREAK").font(League.font(.subheadline)).foregroundStyle(.orange)
                }
            }
            .padding(20)
        }
        .background(League.bg.ignoresSafeArea())
    }

    private func formBox(_ result: String) -> some View {
        let fill: Color
        switch result {
        case "W": fill = League.lime
        case "L": fill = Color.red.opacity(0.8)
        default:  fill = Color.gray.opacity(0.5)
        }
        let text: Color = result == "W" ? League.bg : .white
        return Text(result)
            .font(League.font(.headline))
            .foregroundStyle(text)
            .frame(width: 40, height: 40)
            .background(RoundedRectangle(cornerRadius: 8).fill(fill))
    }

    private func player(_ initials: String, _ name: String, _ color: Color) -> some View {
        VStack(spacing: 6) {
            Text(initials).font(League.font(.title2)).foregroundStyle(League.bg)
                .frame(width: 62, height: 62).background(Circle().fill(color))
            Text(name).font(League.font(.headline)).foregroundStyle(.white)
        }
    }
}

// MARK: - Previews

#Preview("7 · Neon arcade") { Example7() }
#Preview("7 · Neon question") { QuizSample(t: Neon.theme) { NeonGrid() } }
#Preview("8 · Soft clay") { Example8() }
#Preview("8 · Clay question") { QuizSample(t: Clay.theme) { Clay.bg } }
#Preview("9 · Liquid Glass") { Example9() }
#Preview("9 · Glass question") { QuizSample(t: GlassStyle.theme) { GlassBackdrop() } }
#Preview("10 · Clean native") { Example10() }
#Preview("10 · Native question") { QuizSample(t: Native.theme) { Color(.systemGroupedBackground) } }
#Preview("11 · Neo-brutalist") { Example11() }
#Preview("11 · Brutalist question") { QuizSample(t: Brutal.theme) { Brutal.bg } }
#Preview("12 · Pixel retro") { Example12() }
#Preview("12 · Pixel question") { QuizSample(t: Pixel.theme) { Pixel.bg } }
#Preview("13 · Notebook") { Example13() }
#Preview("13 · Notebook question") { QuizSample(t: Notebook.theme) { LinedPaper() } }
#Preview("14 · Sunset bold") { Example14() }
#Preview("14 · Sunset question") { QuizSample(t: Sunset.theme) { Sunset.gradient } }
#Preview("15 · Island map") { Example15() }
#Preview("15 · Island question") {
    QuizSample(t: Island.theme) { LinearGradient(colors: [Island.sea, Island.seaDeep], startPoint: .top, endPoint: .bottom) }
}
#Preview("16 · Space explorer") { Example16() }
#Preview("16 · Space question") { QuizSample(t: Space.theme) { Starfield() } }
#Preview("17 · Bento grid") { Example17() }
#Preview("17 · Bento question") { QuizSample(t: Bento.theme) { Bento.bg } }
#Preview("18 · League night") { Example18() }
#Preview("18 · League question") { QuizSample(t: League.theme) { League.bg } }
#endif
