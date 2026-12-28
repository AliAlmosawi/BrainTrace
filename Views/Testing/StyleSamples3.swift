//
//  StyleSamples3.swift
//  BrainTrace
//
//  TEMPORARY: design directions 19–30. Previews only, Debug builds only.
//  Restyles only — every Home sample shows exactly what the real Home screen has
//  today (greeting, tagline, handle + level, streak, Quick play, Create/Join room,
//  Up next tournament, tabs Home/Play/Tournaments/Profile). No new features.
//  The question screens reuse QuizSample from StyleSamples2.swift.
//
//  Example 19 – Candy pop        Example 25 – Ocean wave
//  Example 20 – Monochrome ink   Example 26 – Paper cut
//  Example 21 – Forest calm      Example 27 – Terminal
//  Example 22 – Comic book       Example 28 – Sticker book
//  Example 23 – Chalkboard       Example 29 – Dark glass
//  Example 24 – Midnight gold    Example 30 – Warm minimal
//  Delete once the look is decided.
//

#if DEBUG
import SwiftUI

// MARK: - The real Home content (DashboardView)

enum Real {
    static let greeting = "Good evening, Sayed"
    static let tagline = "A little curiosity goes a long way."
    static let handle = "@sayed.ali"
    static let level = "Level 3 · Quick Learner"
    static let streak = "4-day streak"
    static let quickTitle = "Quick play"
    static let quickLine = "Your next aha starts here."
    static let quickInfo = "5 questions · 2–4 curious minds · ~3 min"
    static let circle = "Or bring your own circle"
    static let tournament = "Friday Logic Cup"
    static let tournamentInfo = "Fri 8:00 PM · Logic"
    static let tabs: [(icon: String, title: String)] = [
        ("house.fill", "Home"), ("play.circle.fill", "Play"), ("trophy.fill", "Tournaments"), ("person.crop.circle.fill", "Profile")
    ]
}

/// The app's four tabs, coloured per style.
private struct SampleTabBar: View {
    var active: Color
    var inactive: Color
    var background: Color
    var line: Color = .clear
    var design: Font.Design = .rounded

    var body: some View {
        HStack {
            ForEach(Array(Real.tabs.enumerated()), id: \.offset) { index, tab in
                VStack(spacing: 3) {
                    Image(systemName: tab.icon).font(.title3)
                    Text(tab.title).font(.system(.caption2, design: design).weight(.semibold))
                }
                .foregroundStyle(index == 0 ? active : inactive)
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.top, 10)
        .padding(.bottom, 4)
        .background(background.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) { Rectangle().fill(line).frame(height: 1) }
    }
}

/// Screen with a scrolling body and the tab bar pinned at the bottom.
private struct SampleScreen<Content: View, Background: View>: View {
    var tabBar: SampleTabBar
    @ViewBuilder var background: () -> Background
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) { content() }
                    .padding(20)
            }
            tabBar
        }
        .background { background().ignoresSafeArea() }
    }
}

// MARK: - Example 19 · Candy pop

private enum Candy {
    static let bg = rgb(1.00, 0.95, 0.98)
    static let pink = rgb(1.00, 0.35, 0.65)
    static let cyan = rgb(0.25, 0.80, 0.95)
    static let orange = rgb(1.00, 0.62, 0.30)
    static let ink = rgb(0.30, 0.10, 0.35)

    static let theme = SampleTheme(
        name: "Example 19 · Candy pop", ink: ink, muted: ink.opacity(0.55), card: .white, radius: 28,
        softShadow: pink.opacity(0.2), softRadius: 14, accent: pink, right: rgb(0.20, 0.78, 0.55),
        wrong: rgb(1.0, 0.40, 0.35), weight: .heavy)
}

private struct Example19: View {
    var body: some View {
        SampleScreen(tabBar: SampleTabBar(active: Candy.pink, inactive: Candy.ink.opacity(0.35), background: .white)) {
            ZStack {
                Candy.bg
                Circle().fill(Candy.pink.opacity(0.25)).frame(width: 260).blur(radius: 40).offset(x: 140, y: -320)
                Circle().fill(Candy.cyan.opacity(0.25)).frame(width: 240).blur(radius: 40).offset(x: -150, y: 40)
            }
        } content: {
            SampleTag(text: "Example 19 · Candy pop", color: Candy.ink)
            HStack(spacing: 12) {
                Circle().fill(LinearGradient(colors: [Candy.pink, Candy.orange], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 46, height: 46)
                    .overlay(Text("SA").font(.system(.subheadline, design: .rounded).weight(.black)).foregroundStyle(.white))
                VStack(alignment: .leading, spacing: 1) {
                    Text(Real.handle).font(.system(.headline, design: .rounded).weight(.heavy))
                    Text(Real.level).font(.system(.caption, design: .rounded).weight(.semibold)).opacity(0.6)
                }
                Spacer()
                Text("🔥 " + Real.streak).font(.system(.caption, design: .rounded).weight(.heavy))
                    .padding(.horizontal, 10).padding(.vertical, 7)
                    .background(Capsule().fill(Candy.orange.opacity(0.2)))
            }
            .foregroundStyle(Candy.ink)

            VStack(alignment: .leading, spacing: 4) {
                Text(Real.greeting).font(.system(.title, design: .rounded).weight(.black))
                Text(Real.tagline).font(.system(.subheadline, design: .rounded).weight(.medium)).opacity(0.65)
            }
            .foregroundStyle(Candy.ink)

            VStack(alignment: .leading, spacing: 8) {
                Text(Real.quickTitle).font(.system(.title2, design: .rounded).weight(.black))
                Text(Real.quickLine).font(.system(.headline, design: .rounded).weight(.semibold))
                Text(Real.quickInfo).font(.system(.caption, design: .rounded).weight(.semibold)).opacity(0.85)
                Text("Play")
                    .font(.system(.headline, design: .rounded).weight(.black))
                    .foregroundStyle(Candy.pink)
                    .frame(maxWidth: .infinity).padding(.vertical, 14)
                    .background(Capsule().fill(.white))
                    .padding(.top, 8)
            }
            .foregroundStyle(.white)
            .padding(20)
            .background(RoundedRectangle(cornerRadius: 30)
                .fill(LinearGradient(colors: [Candy.pink, Candy.orange], startPoint: .topLeading, endPoint: .bottomTrailing)))
            .shadow(color: Candy.pink.opacity(0.35), radius: 16, y: 10)

            Text(Real.circle).font(.system(.headline, design: .rounded).weight(.heavy)).foregroundStyle(Candy.ink)
            HStack(spacing: 12) {
                candyButton("Create room", "plus", Candy.cyan)
                candyButton("Join room", "number", Candy.orange)
            }

            Text("Up next").font(.system(.headline, design: .rounded).weight(.heavy)).foregroundStyle(Candy.ink)
            HStack(spacing: 12) {
                Image(systemName: "trophy.fill").foregroundStyle(.white)
                    .frame(width: 44, height: 44).background(Circle().fill(Candy.cyan))
                VStack(alignment: .leading) {
                    Text(Real.tournament).font(.system(.headline, design: .rounded).weight(.heavy))
                    Text(Real.tournamentInfo).font(.system(.caption, design: .rounded)).opacity(0.6)
                }
                Spacer()
                Text("Open").font(.system(.caption, design: .rounded).weight(.black)).foregroundStyle(Candy.pink)
            }
            .foregroundStyle(Candy.ink)
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 24).fill(.white))
        }
    }

    private func candyButton(_ title: String, _ icon: String, _ color: Color) -> some View {
        Label(title, systemImage: icon)
            .font(.system(.subheadline, design: .rounded).weight(.heavy))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity).padding(.vertical, 14)
            .background(Capsule().fill(color))
            .shadow(color: color.opacity(0.4), radius: 8, y: 5)
    }
}

// MARK: - Example 20 · Monochrome ink

private enum Ink {
    static let red = rgb(0.90, 0.15, 0.15)
    static let theme = SampleTheme(
        name: "Example 20 · Monochrome ink", ink: .black, muted: .black.opacity(0.5), card: .white,
        border: .black, borderWidth: 1.5, radius: 0, accent: .black, right: .black, wrong: red,
        design: .serif, weight: .bold)
}

private struct Example20: View {
    var body: some View {
        SampleScreen(tabBar: SampleTabBar(active: .black, inactive: .black.opacity(0.3), background: .white,
                                          line: .black, design: .serif)) {
            Color.white
        } content: {
            SampleTag(text: "Example 20 · Monochrome ink", color: .black)
            HStack {
                Text(Real.handle.uppercased()).font(.system(.caption, design: .monospaced).weight(.bold))
                Spacer()
                Text(Real.streak.uppercased()).font(.system(.caption, design: .monospaced).weight(.bold)).foregroundStyle(Ink.red)
            }
            Rectangle().frame(height: 2)
            Text(Real.greeting + ".").font(.system(size: 46, weight: .black, design: .serif)).lineSpacing(-4)
            Text(Real.tagline).font(.system(.title3, design: .serif)).italic()
            Text(Real.level).font(.system(.caption, design: .monospaced).weight(.bold)).opacity(0.6)

            VStack(alignment: .leading, spacing: 6) {
                Rectangle().frame(height: 1)
                Text("No. 1 — " + Real.quickTitle).font(.system(.caption, design: .monospaced).weight(.bold))
                Text(Real.quickLine).font(.system(.title2, design: .serif).weight(.bold))
                Text(Real.quickInfo).font(.system(.subheadline, design: .serif)).opacity(0.7)
                HStack {
                    Text("Play").font(.system(.headline, design: .serif).weight(.bold))
                    Spacer()
                    Image(systemName: "arrow.right")
                }
                .foregroundStyle(.white)
                .padding(16)
                .background(Ink.red)
                .padding(.top, 6)
            }

            VStack(alignment: .leading, spacing: 6) {
                Rectangle().frame(height: 1)
                Text("No. 2 — " + Real.circle).font(.system(.caption, design: .monospaced).weight(.bold))
                HStack(spacing: 0) {
                    Text("Create room").frame(maxWidth: .infinity).padding(.vertical, 14)
                        .overlay(Rectangle().stroke(.black, lineWidth: 1.5))
                    Text("Join room").frame(maxWidth: .infinity).padding(.vertical, 14)
                        .overlay(Rectangle().stroke(.black, lineWidth: 1.5))
                }
                .font(.system(.headline, design: .serif))
            }

            VStack(alignment: .leading, spacing: 6) {
                Rectangle().frame(height: 1)
                HStack {
                    Text("No. 3 — Up next").font(.system(.caption, design: .monospaced).weight(.bold))
                    Spacer()
                    Text("Tournaments →").font(.system(.caption, design: .monospaced).weight(.bold))
                }
                HStack(alignment: .firstTextBaseline) {
                    Text(Real.tournament).font(.system(.title3, design: .serif).weight(.bold))
                    Spacer()
                    Text("OPEN").font(.system(.caption, design: .monospaced).weight(.bold)).foregroundStyle(Ink.red)
                }
                Text(Real.tournamentInfo).font(.system(.subheadline, design: .serif)).italic().opacity(0.7)
            }
        }
        .foregroundStyle(.black)
    }
}

// MARK: - Example 21 · Forest calm

private enum Forest {
    static let bg = rgb(0.93, 0.96, 0.91)
    static let deep = rgb(0.12, 0.33, 0.24)
    static let leaf = rgb(0.40, 0.68, 0.42)
    static let moss = rgb(0.80, 0.88, 0.74)
    static let sun = rgb(0.98, 0.78, 0.40)

    static let theme = SampleTheme(
        name: "Example 21 · Forest calm", ink: deep, muted: deep.opacity(0.55), card: .white, radius: 22,
        softShadow: deep.opacity(0.08), softRadius: 10, accent: deep, right: leaf, wrong: rgb(0.85, 0.40, 0.30))
}

private struct Example21: View {
    var body: some View {
        SampleScreen(tabBar: SampleTabBar(active: Forest.deep, inactive: Forest.deep.opacity(0.35), background: Forest.bg,
                                          line: Forest.moss)) {
            Forest.bg
        } content: {
            SampleTag(text: "Example 21 · Forest calm", color: Forest.deep)
            HStack(spacing: 10) {
                Image(systemName: "leaf.fill").font(.title2).foregroundStyle(Forest.leaf)
                    .frame(width: 44, height: 44).background(Circle().fill(Forest.moss))
                VStack(alignment: .leading, spacing: 1) {
                    Text(Real.handle).font(.system(.subheadline, design: .rounded).weight(.bold))
                    Text(Real.level).font(.system(.caption, design: .rounded)).opacity(0.65)
                }
                Spacer()
                Label(Real.streak, systemImage: "sun.max.fill").font(.system(.caption, design: .rounded).weight(.bold))
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .background(Capsule().fill(Forest.sun.opacity(0.35)))
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(Real.greeting).font(.system(.title, design: .rounded).weight(.bold))
                Text(Real.tagline).font(.system(.subheadline, design: .rounded)).opacity(0.65)
            }

            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(Real.quickTitle).font(.system(.title3, design: .rounded).weight(.bold))
                    Spacer()
                    Image(systemName: "tree.fill").font(.largeTitle).foregroundStyle(Forest.moss.opacity(0.5))
                }
                Text(Real.quickLine).font(.system(.headline, design: .rounded))
                Text(Real.quickInfo).font(.system(.caption, design: .rounded)).opacity(0.8)
                Text("Play").font(.system(.headline, design: .rounded).weight(.bold)).foregroundStyle(Forest.deep)
                    .frame(maxWidth: .infinity).padding(.vertical, 14)
                    .background(Capsule().fill(Forest.sun))
            }
            .foregroundStyle(.white)
            .padding(20)
            .background(RoundedRectangle(cornerRadius: 26).fill(Forest.deep))

            Text(Real.circle).font(.system(.headline, design: .rounded).weight(.bold))
            HStack(spacing: 12) {
                forestButton("Create room", "plus")
                forestButton("Join room", "arrow.right.circle")
            }

            HStack {
                Text("Up next").font(.system(.headline, design: .rounded).weight(.bold))
                Spacer()
                Text("Tournaments →").font(.system(.subheadline, design: .rounded)).foregroundStyle(Forest.leaf)
            }
            HStack(spacing: 12) {
                Image(systemName: "trophy").foregroundStyle(Forest.deep)
                    .frame(width: 42, height: 42).background(RoundedRectangle(cornerRadius: 12).fill(Forest.moss))
                VStack(alignment: .leading) {
                    Text(Real.tournament).font(.system(.subheadline, design: .rounded).weight(.bold))
                    Text(Real.tournamentInfo).font(.system(.caption, design: .rounded)).opacity(0.6)
                }
                Spacer()
                Text("Open").font(.system(.caption, design: .rounded).weight(.bold)).foregroundStyle(Forest.leaf)
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 18).fill(.white))
        }
        .foregroundStyle(Forest.deep)
    }

    private func forestButton(_ title: String, _ icon: String) -> some View {
        Label(title, systemImage: icon)
            .font(.system(.subheadline, design: .rounded).weight(.semibold))
            .frame(maxWidth: .infinity).padding(.vertical, 14)
            .background(RoundedRectangle(cornerRadius: 16).fill(.white))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(Forest.moss, lineWidth: 1.5))
    }
}

// MARK: - Example 22 · Comic book

private enum Comic {
    static let yellow = rgb(1.00, 0.88, 0.20)
    static let red = rgb(0.92, 0.18, 0.18)
    static let blue = rgb(0.15, 0.45, 0.95)

    static let theme = SampleTheme(
        name: "Example 22 · Comic book", ink: .black, muted: .black.opacity(0.6), card: .white,
        border: .black, borderWidth: 3, radius: 4, hardShadow: .black, shadowOffset: CGSize(width: 4, height: 4),
        accent: red, accentShadow: .black, right: rgb(0.15, 0.70, 0.35), wrong: red, design: .default,
        weight: .black, uppercaseButtons: true)
}

/// Halftone dots, like printed comics.
private struct Halftone: View {
    var body: some View {
        Canvas { context, size in
            for x in stride(from: 0.0, through: size.width, by: 14) {
                for y in stride(from: 0.0, through: size.height, by: 14) {
                    let r = 1.0 + 2.5 * (y / max(size.height, 1))
                    context.fill(Path(ellipseIn: CGRect(x: x, y: y, width: r, height: r)), with: .color(.black.opacity(0.12)))
                }
            }
        }
        .background(Comic.yellow)
    }
}

private struct ComicPanel<Content: View>: View {
    var color: Color = .white
    @ViewBuilder var content: () -> Content
    var body: some View {
        VStack(alignment: .leading, spacing: 8) { content() }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(color)
            .overlay(Rectangle().stroke(.black, lineWidth: 3))
            .background(Rectangle().fill(.black).offset(x: 4, y: 4))
            .padding(.trailing, 4).padding(.bottom, 4)
    }
}

private struct Example22: View {
    var body: some View {
        SampleScreen(tabBar: SampleTabBar(active: Comic.red, inactive: .black.opacity(0.45), background: .white,
                                          line: .black, design: .default)) {
            Halftone()
        } content: {
            SampleTag(text: "Example 22 · Comic book", color: .black)
            HStack(alignment: .top) {
                // Speech bubble greeting
                VStack(alignment: .leading, spacing: 4) {
                    Text(Real.greeting.uppercased() + "!").font(.system(.title2, weight: .black))
                    Text(Real.tagline).font(.system(.subheadline, weight: .semibold))
                }
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 22).fill(.white))
                .overlay(RoundedRectangle(cornerRadius: 22).stroke(.black, lineWidth: 3))
                .overlay(alignment: .bottomLeading) {
                    Image(systemName: "arrowtriangle.down.fill").font(.title).foregroundStyle(.white)
                        .overlay(Image(systemName: "arrowtriangle.down").font(.title).foregroundStyle(.black))
                        .offset(x: 26, y: 22)
                }
                Spacer(minLength: 8)
                Text("🔥4")
                    .font(.system(.title3, weight: .black))
                    .padding(10)
                    .background(Circle().fill(Comic.red))
                    .overlay(Circle().stroke(.black, lineWidth: 3))
                    .rotationEffect(.degrees(10))
            }
            HStack {
                Text(Real.handle).font(.system(.headline, weight: .black))
                Text("· " + Real.level).font(.system(.subheadline, weight: .bold))
            }
            .padding(.top, 10)

            ComicPanel(color: Comic.blue) {
                Text(Real.quickTitle.uppercased()).font(.system(.title, weight: .black)).foregroundStyle(.white)
                Text(Real.quickLine).font(.system(.headline, weight: .heavy)).foregroundStyle(.white)
                Text(Real.quickInfo).font(.system(.caption, weight: .bold)).foregroundStyle(.white.opacity(0.9))
                Text("PLAY!")
                    .font(.system(.title2, weight: .black))
                    .frame(maxWidth: .infinity).padding(.vertical, 10)
                    .background(Comic.yellow)
                    .overlay(Rectangle().stroke(.black, lineWidth: 3))
                    .rotationEffect(.degrees(-1.5))
                    .padding(.top, 6)
            }

            Text(Real.circle.uppercased()).font(.system(.headline, weight: .black))
            HStack(spacing: 14) {
                ComicPanel { Label("CREATE ROOM", systemImage: "plus").font(.system(.subheadline, weight: .black)).lineLimit(1).minimumScaleFactor(0.8) }
                ComicPanel { Label("JOIN ROOM", systemImage: "number").font(.system(.subheadline, weight: .black)).lineLimit(1).minimumScaleFactor(0.8) }
            }

            ComicPanel {
                Text("UP NEXT…").font(.system(.caption, weight: .black)).foregroundStyle(Comic.red)
                HStack {
                    VStack(alignment: .leading) {
                        Text(Real.tournament.uppercased()).font(.system(.headline, weight: .black))
                        Text(Real.tournamentInfo).font(.system(.caption, weight: .bold))
                    }
                    Spacer()
                    Text("OPEN").font(.system(.caption, weight: .black)).padding(6).background(Comic.yellow)
                        .overlay(Rectangle().stroke(.black, lineWidth: 2))
                }
            }
        }
        .foregroundStyle(.black)
    }
}

// MARK: - Example 23 · Chalkboard

private enum Chalk {
    static let board = rgb(0.15, 0.27, 0.21)
    static let chalk = Color.white.opacity(0.92)
    static let yellow = rgb(1.0, 0.92, 0.55)
    static let pink = rgb(1.0, 0.70, 0.75)
    static let blue = rgb(0.65, 0.85, 1.0)

    static func font(_ size: CGFloat) -> Font { .custom("ChalkboardSE-Bold", size: size) }

    static let theme = SampleTheme(
        name: "Example 23 · Chalkboard", ink: chalk, muted: chalk.opacity(0.6), card: board,
        border: chalk.opacity(0.7), borderWidth: 2, radius: 12, accent: yellow, onAccent: board,
        right: rgb(0.40, 0.80, 0.50), wrong: rgb(0.95, 0.45, 0.45), dark: true)
}

private struct ChalkBox<Content: View>: View {
    var color: Color = Chalk.chalk
    @ViewBuilder var content: () -> Content
    var body: some View {
        VStack(alignment: .leading, spacing: 8) { content() }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(RoundedRectangle(cornerRadius: 12)
                .stroke(color.opacity(0.8), style: StrokeStyle(lineWidth: 2, dash: [8, 4])))
    }
}

private struct Example23: View {
    var body: some View {
        SampleScreen(tabBar: SampleTabBar(active: Chalk.yellow, inactive: Chalk.chalk.opacity(0.5),
                                          background: rgb(0.45, 0.30, 0.18))) {
            Chalk.board
        } content: {
            SampleTag(text: "Example 23 · Chalkboard", color: Chalk.chalk)
            HStack {
                Text(Real.handle).font(Chalk.font(16))
                Spacer()
                Text("✱ " + Real.streak).font(Chalk.font(15)).foregroundStyle(Chalk.pink)
            }
            Text(Real.greeting).font(Chalk.font(32))
            Text(Real.tagline).font(Chalk.font(16)).opacity(0.75)
            Text(Real.level).font(Chalk.font(14)).foregroundStyle(Chalk.blue)

            ChalkBox(color: Chalk.yellow) {
                Text(Real.quickTitle).font(Chalk.font(24)).foregroundStyle(Chalk.yellow)
                Text(Real.quickLine).font(Chalk.font(17))
                Text(Real.quickInfo).font(Chalk.font(13)).opacity(0.75)
                Text("Play  →")
                    .font(Chalk.font(20))
                    .foregroundStyle(Chalk.board)
                    .frame(maxWidth: .infinity).padding(.vertical, 12)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Chalk.yellow))
            }

            Text(Real.circle).font(Chalk.font(18))
            HStack(spacing: 12) {
                ChalkBox { Text("+ Create room").font(Chalk.font(16)) }
                ChalkBox { Text("# Join room").font(Chalk.font(16)) }
            }

            Text("Up next ↓").font(Chalk.font(18))
            ChalkBox(color: Chalk.blue) {
                HStack {
                    VStack(alignment: .leading) {
                        Text(Real.tournament).font(Chalk.font(18))
                        Text(Real.tournamentInfo).font(Chalk.font(13)).opacity(0.75)
                    }
                    Spacer()
                    Text("Open!").font(Chalk.font(15)).foregroundStyle(Chalk.blue)
                }
            }
        }
        .foregroundStyle(Chalk.chalk)
    }
}

// MARK: - Example 24 · Midnight gold

private enum Gold {
    static let bg = rgb(0.05, 0.07, 0.15)
    static let panel = rgb(0.09, 0.12, 0.23)
    static let gold = rgb(0.88, 0.72, 0.38)
    static let cream = rgb(0.96, 0.93, 0.85)

    static let theme = SampleTheme(
        name: "Example 24 · Midnight gold", ink: cream, muted: cream.opacity(0.55), card: panel,
        border: gold.opacity(0.45), borderWidth: 1, radius: 16, accent: gold, onAccent: bg,
        right: rgb(0.35, 0.75, 0.55), wrong: rgb(0.90, 0.40, 0.40), design: .serif, weight: .semibold, dark: true)
}

private struct Example24: View {
    var body: some View {
        SampleScreen(tabBar: SampleTabBar(active: Gold.gold, inactive: Gold.cream.opacity(0.4), background: Gold.bg,
                                          line: Gold.gold.opacity(0.25), design: .serif)) {
            RadialGradient(colors: [rgb(0.12, 0.16, 0.32), Gold.bg], center: .top, startRadius: 10, endRadius: 500)
        } content: {
            SampleTag(text: "Example 24 · Midnight gold", color: Gold.cream)
            HStack(spacing: 12) {
                Circle().stroke(Gold.gold, lineWidth: 1.5).frame(width: 46, height: 46)
                    .overlay(Text("SA").font(.system(.subheadline, design: .serif).weight(.bold)).foregroundStyle(Gold.gold))
                VStack(alignment: .leading, spacing: 1) {
                    Text(Real.handle).font(.system(.subheadline, design: .serif).weight(.semibold))
                    Text(Real.level).font(.system(.caption, design: .serif)).foregroundStyle(Gold.gold)
                }
                Spacer()
                Text(Real.streak).font(.system(.caption, design: .serif).weight(.semibold)).foregroundStyle(Gold.gold)
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .overlay(Capsule().stroke(Gold.gold.opacity(0.6), lineWidth: 1))
            }
            VStack(alignment: .leading, spacing: 6) {
                Text(Real.greeting).font(.system(size: 34, weight: .medium, design: .serif))
                Text(Real.tagline).font(.system(.subheadline, design: .serif)).italic().opacity(0.65)
            }

            VStack(spacing: 10) {
                Image(systemName: "laurel.leading").font(.title).foregroundStyle(Gold.gold)
                    .overlay(alignment: .trailing) {
                        Image(systemName: "laurel.trailing").font(.title).foregroundStyle(Gold.gold).offset(x: 40)
                    }
                    .offset(x: -20)
                Text(Real.quickTitle.uppercased()).font(.system(.caption, design: .serif).weight(.bold)).kerning(3)
                    .foregroundStyle(Gold.gold)
                Text(Real.quickLine).font(.system(.title2, design: .serif).weight(.medium))
                Text(Real.quickInfo).font(.system(.caption, design: .serif)).opacity(0.6)
                Text("Play")
                    .font(.system(.headline, design: .serif).weight(.bold))
                    .foregroundStyle(Gold.bg)
                    .frame(maxWidth: .infinity).padding(.vertical, 14)
                    .background(Capsule().fill(LinearGradient(colors: [rgb(0.98, 0.85, 0.55), Gold.gold],
                                                              startPoint: .top, endPoint: .bottom)))
                    .padding(.top, 4)
            }
            .multilineTextAlignment(.center)
            .padding(22)
            .frame(maxWidth: .infinity)
            .background(RoundedRectangle(cornerRadius: 20).fill(Gold.panel))
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(Gold.gold.opacity(0.45), lineWidth: 1))

            HStack(spacing: 12) {
                goldButton("Create room")
                goldButton("Join room")
            }

            HStack(spacing: 12) {
                Image(systemName: "trophy.fill").foregroundStyle(Gold.gold)
                VStack(alignment: .leading) {
                    Text("Up next · " + Real.tournament).font(.system(.subheadline, design: .serif).weight(.semibold))
                    Text(Real.tournamentInfo).font(.system(.caption, design: .serif)).opacity(0.6)
                }
                Spacer()
                Text("Open").font(.system(.caption, design: .serif).weight(.bold)).foregroundStyle(Gold.gold)
            }
            .padding(14)
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Gold.gold.opacity(0.3), lineWidth: 1))
        }
        .foregroundStyle(Gold.cream)
    }

    private func goldButton(_ title: String) -> some View {
        Text(title)
            .font(.system(.subheadline, design: .serif).weight(.semibold))
            .foregroundStyle(Gold.gold)
            .frame(maxWidth: .infinity).padding(.vertical, 13)
            .overlay(Capsule().stroke(Gold.gold.opacity(0.6), lineWidth: 1))
    }
}

// MARK: - Example 25 · Ocean wave

private enum Ocean {
    static let top = rgb(0.85, 0.97, 1.00)
    static let aqua = rgb(0.10, 0.70, 0.80)
    static let deep = rgb(0.05, 0.35, 0.55)
    static let coral = rgb(1.00, 0.50, 0.42)

    static let theme = SampleTheme(
        name: "Example 25 · Ocean wave", ink: deep, muted: deep.opacity(0.55), card: .white, radius: 22,
        softShadow: aqua.opacity(0.2), softRadius: 12, accent: aqua, right: rgb(0.15, 0.70, 0.50), wrong: coral)
}

private struct Wave: Shape {
    var amplitude: CGFloat = 14
    var phase: CGFloat = 0
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 0, y: rect.minY + amplitude))
        for x in stride(from: 0, through: rect.width, by: 4) {
            let y = rect.minY + amplitude + sin(x / rect.width * .pi * 3 + phase) * amplitude
            path.addLine(to: CGPoint(x: x, y: y))
        }
        path.addLine(to: CGPoint(x: rect.width, y: rect.maxY))
        path.addLine(to: CGPoint(x: 0, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

private struct OceanBackground: View {
    var body: some View {
        ZStack(alignment: .bottom) {
            LinearGradient(colors: [Ocean.top, .white], startPoint: .top, endPoint: .bottom)
            Wave(amplitude: 16, phase: 0).fill(Ocean.aqua.opacity(0.18)).frame(height: 260)
            Wave(amplitude: 12, phase: 1.5).fill(Ocean.aqua.opacity(0.22)).frame(height: 200)
        }
    }
}

private struct Example25: View {
    var body: some View {
        SampleScreen(tabBar: SampleTabBar(active: Ocean.aqua, inactive: Ocean.deep.opacity(0.35), background: .white)) {
            OceanBackground()
        } content: {
            SampleTag(text: "Example 25 · Ocean wave", color: Ocean.deep)
            HStack(spacing: 10) {
                Circle().fill(Ocean.aqua).frame(width: 44, height: 44)
                    .overlay(Text("SA").font(.system(.subheadline, design: .rounded).weight(.bold)).foregroundStyle(.white))
                VStack(alignment: .leading, spacing: 1) {
                    Text(Real.handle).font(.system(.subheadline, design: .rounded).weight(.bold))
                    Text(Real.level).font(.system(.caption, design: .rounded)).opacity(0.6)
                }
                Spacer()
                Label(Real.streak, systemImage: "flame.fill").font(.system(.caption, design: .rounded).weight(.bold))
                    .foregroundStyle(Ocean.coral)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(Real.greeting).font(.system(.title, design: .rounded).weight(.bold))
                Text(Real.tagline).font(.system(.subheadline, design: .rounded)).opacity(0.6)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text(Real.quickTitle).font(.system(.title3, design: .rounded).weight(.heavy))
                Text(Real.quickLine).font(.system(.headline, design: .rounded))
                Text(Real.quickInfo).font(.system(.caption, design: .rounded)).opacity(0.85)
                Text("Play").font(.system(.headline, design: .rounded).weight(.bold)).foregroundStyle(Ocean.deep)
                    .frame(maxWidth: .infinity).padding(.vertical, 14)
                    .background(Capsule().fill(.white))
                    .padding(.top, 6)
            }
            .foregroundStyle(.white)
            .padding(20)
            .background(
                RoundedRectangle(cornerRadius: 26)
                    .fill(LinearGradient(colors: [Ocean.aqua, Ocean.deep], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .overlay(alignment: .bottom) {
                        Wave(amplitude: 8).fill(.white.opacity(0.1)).frame(height: 60)
                            .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: 26, bottomTrailingRadius: 26))
                    }
            )

            Text(Real.circle).font(.system(.headline, design: .rounded).weight(.bold))
            HStack(spacing: 12) {
                oceanButton("Create room", "plus")
                oceanButton("Join room", "number")
            }
            HStack(spacing: 12) {
                Image(systemName: "trophy.fill").foregroundStyle(Ocean.coral)
                    .frame(width: 42, height: 42).background(Circle().fill(Ocean.coral.opacity(0.15)))
                VStack(alignment: .leading) {
                    Text(Real.tournament).font(.system(.subheadline, design: .rounded).weight(.bold))
                    Text(Real.tournamentInfo).font(.system(.caption, design: .rounded)).opacity(0.6)
                }
                Spacer()
                Text("Open").font(.system(.caption, design: .rounded).weight(.bold)).foregroundStyle(Ocean.aqua)
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 20).fill(.white).shadow(color: Ocean.aqua.opacity(0.15), radius: 10, y: 4))
        }
        .foregroundStyle(Ocean.deep)
    }

    private func oceanButton(_ title: String, _ icon: String) -> some View {
        Label(title, systemImage: icon)
            .font(.system(.subheadline, design: .rounded).weight(.bold))
            .frame(maxWidth: .infinity).padding(.vertical, 14)
            .background(Capsule().fill(.white).shadow(color: Ocean.aqua.opacity(0.2), radius: 8, y: 4))
    }
}

// MARK: - Example 26 · Paper cut

private enum PaperCut {
    static let bg = rgb(1.00, 0.95, 0.88)
    static let layers = [rgb(1.00, 0.55, 0.35), rgb(1.00, 0.70, 0.45), rgb(1.00, 0.84, 0.62)]
    static let ink = rgb(0.35, 0.18, 0.10)
    static let teal = rgb(0.15, 0.55, 0.55)

    static let theme = SampleTheme(
        name: "Example 26 · Paper cut", ink: ink, muted: ink.opacity(0.55), card: .white, radius: 20,
        hardShadow: layers[2], shadowOffset: CGSize(width: 0, height: 6), softShadow: .black.opacity(0.08), softRadius: 6,
        accent: layers[0], accentShadow: rgb(0.80, 0.38, 0.22), right: teal, wrong: rgb(0.85, 0.25, 0.25))
}

/// A card with stacked paper layers peeking out underneath.
private struct LayeredCard<Content: View>: View {
    var colors: [Color]
    @ViewBuilder var content: () -> Content
    var body: some View {
        VStack(alignment: .leading, spacing: 8) { content() }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 24).fill(colors[0]).shadow(color: .black.opacity(0.12), radius: 3, y: 2))
            .background(RoundedRectangle(cornerRadius: 24).fill(colors[1]).offset(y: 8).shadow(color: .black.opacity(0.1), radius: 3, y: 2))
            .background(RoundedRectangle(cornerRadius: 24).fill(colors[2]).offset(y: 16).shadow(color: .black.opacity(0.08), radius: 3, y: 2))
            .padding(.bottom, 16)
    }
}

private struct Example26: View {
    var body: some View {
        SampleScreen(tabBar: SampleTabBar(active: PaperCut.layers[0], inactive: PaperCut.ink.opacity(0.35), background: .white)) {
            ZStack(alignment: .top) {
                PaperCut.bg
                // Paper hills behind the header
                Ellipse().fill(PaperCut.layers[2]).frame(width: 500, height: 260).offset(x: 120, y: -150)
                    .shadow(color: .black.opacity(0.08), radius: 4, y: 3)
                Ellipse().fill(PaperCut.layers[1]).frame(width: 420, height: 220).offset(x: 170, y: -160)
                    .shadow(color: .black.opacity(0.08), radius: 4, y: 3)
            }
        } content: {
            SampleTag(text: "Example 26 · Paper cut", color: PaperCut.ink)
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text(Real.handle).font(.system(.subheadline, design: .rounded).weight(.bold))
                    Text(Real.level).font(.system(.caption, design: .rounded)).opacity(0.65)
                }
                Spacer()
                Text("🔥 " + Real.streak).font(.system(.caption, design: .rounded).weight(.bold))
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .background(Capsule().fill(.white).shadow(color: .black.opacity(0.1), radius: 2, y: 2))
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(Real.greeting).font(.system(.title, design: .rounded).weight(.heavy))
                Text(Real.tagline).font(.system(.subheadline, design: .rounded)).opacity(0.65)
            }

            LayeredCard(colors: PaperCut.layers) {
                Text(Real.quickTitle).font(.system(.title2, design: .rounded).weight(.heavy)).foregroundStyle(.white)
                Text(Real.quickLine).font(.system(.headline, design: .rounded)).foregroundStyle(.white)
                Text(Real.quickInfo).font(.system(.caption, design: .rounded).weight(.semibold)).foregroundStyle(.white.opacity(0.9))
                Text("Play").font(.system(.headline, design: .rounded).weight(.heavy)).foregroundStyle(PaperCut.layers[0])
                    .frame(maxWidth: .infinity).padding(.vertical, 14)
                    .background(Capsule().fill(.white).shadow(color: .black.opacity(0.12), radius: 2, y: 3))
                    .padding(.top, 6)
            }

            Text(Real.circle).font(.system(.headline, design: .rounded).weight(.heavy))
            HStack(spacing: 12) {
                LayeredCard(colors: [.white, rgb(0.93, 0.93, 0.93), rgb(0.86, 0.86, 0.86)]) {
                    Label("Create room", systemImage: "plus").font(.system(.subheadline, design: .rounded).weight(.bold))
                }
                LayeredCard(colors: [.white, rgb(0.93, 0.93, 0.93), rgb(0.86, 0.86, 0.86)]) {
                    Label("Join room", systemImage: "number").font(.system(.subheadline, design: .rounded).weight(.bold))
                }
            }

            LayeredCard(colors: [PaperCut.teal, rgb(0.30, 0.68, 0.66), rgb(0.55, 0.80, 0.78)]) {
                Text("Up next").font(.system(.caption, design: .rounded).weight(.heavy)).opacity(0.85)
                HStack {
                    VStack(alignment: .leading) {
                        Text(Real.tournament).font(.system(.headline, design: .rounded).weight(.heavy))
                        Text(Real.tournamentInfo).font(.system(.caption, design: .rounded)).opacity(0.85)
                    }
                    Spacer()
                    Text("Open").font(.system(.caption, design: .rounded).weight(.heavy))
                        .padding(.horizontal, 10).padding(.vertical, 5).background(Capsule().fill(.white.opacity(0.25)))
                }
            }
            .foregroundStyle(.white)
        }
        .foregroundStyle(PaperCut.ink)
    }
}

// MARK: - Example 27 · Terminal

private enum Terminal {
    static let bg = rgb(0.04, 0.06, 0.05)
    static let green = rgb(0.30, 1.00, 0.45)
    static let dim = rgb(0.30, 1.00, 0.45).opacity(0.55)
    static let amber = rgb(1.00, 0.75, 0.25)

    static func font(_ style: Font.TextStyle, _ weight: Font.Weight = .regular) -> Font {
        .system(style, design: .monospaced).weight(weight)
    }

    static let theme = SampleTheme(
        name: "Example 27 · Terminal", ink: green, muted: dim, card: bg, border: dim, borderWidth: 1, radius: 2,
        accent: green, onAccent: bg, right: rgb(0.15, 0.65, 0.30), wrong: rgb(0.85, 0.25, 0.25),
        design: .monospaced, weight: .bold, uppercaseButtons: true, dark: true)
}

private struct Example27: View {
    var body: some View {
        SampleScreen(tabBar: SampleTabBar(active: Terminal.green, inactive: Terminal.dim, background: Terminal.bg,
                                          line: Terminal.dim, design: .monospaced)) {
            Terminal.bg
        } content: {
            SampleTag(text: "Example 27 · Terminal", color: Terminal.green)
            Text("braintrace v1.0 — " + Real.handle).font(Terminal.font(.caption)).foregroundStyle(Terminal.dim)
            VStack(alignment: .leading, spacing: 4) {
                Text("> " + Real.greeting).font(Terminal.font(.title2, .bold))
                Text("  " + Real.tagline).font(Terminal.font(.subheadline)).foregroundStyle(Terminal.dim)
            }
            HStack {
                Text("[" + Real.level + "]").font(Terminal.font(.caption, .bold))
                Spacer()
                Text("streak=4d").font(Terminal.font(.caption, .bold)).foregroundStyle(Terminal.amber)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("$ quick_play").font(Terminal.font(.headline, .bold))
                Text("# " + Real.quickLine).font(Terminal.font(.subheadline)).foregroundStyle(Terminal.dim)
                Text("# " + Real.quickInfo).font(Terminal.font(.caption)).foregroundStyle(Terminal.dim)
                HStack(spacing: 0) {
                    Text("[ PLAY ]").font(Terminal.font(.headline, .heavy)).foregroundStyle(Terminal.bg)
                        .padding(.horizontal, 16).padding(.vertical, 10)
                        .background(Terminal.green)
                    Text(" █").font(Terminal.font(.headline)).foregroundStyle(Terminal.green)
                }
                .padding(.top, 6)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(Rectangle().stroke(Terminal.dim, lineWidth: 1))

            Text("// " + Real.circle).font(Terminal.font(.subheadline, .bold)).foregroundStyle(Terminal.dim)
            HStack(spacing: 12) {
                Text("[ CREATE ROOM ]").frame(maxWidth: .infinity).padding(.vertical, 12)
                    .overlay(Rectangle().stroke(Terminal.green, lineWidth: 1))
                Text("[ JOIN ROOM ]").frame(maxWidth: .infinity).padding(.vertical, 12)
                    .overlay(Rectangle().stroke(Terminal.green, lineWidth: 1))
            }
            .font(Terminal.font(.caption, .bold))

            VStack(alignment: .leading, spacing: 4) {
                Text("// up next").font(Terminal.font(.subheadline, .bold)).foregroundStyle(Terminal.dim)
                Text("\(Real.tournament)  \(Real.tournamentInfo)  [OPEN]").font(Terminal.font(.caption, .bold))
                    .foregroundStyle(Terminal.amber)
            }
        }
        .foregroundStyle(Terminal.green)
    }
}

// MARK: - Example 28 · Sticker book

private enum Sticker {
    static let kraft = rgb(0.82, 0.70, 0.54)
    static let ink = rgb(0.20, 0.15, 0.12)
    static let colors = [rgb(1.0, 0.45, 0.45), rgb(0.35, 0.65, 1.0), rgb(1.0, 0.80, 0.25), rgb(0.45, 0.80, 0.50)]

    static let theme = SampleTheme(
        name: "Example 28 · Sticker book", ink: ink, muted: ink.opacity(0.6), card: .white, radius: 18,
        softShadow: .black.opacity(0.25), softRadius: 4, accent: colors[0], right: colors[3], wrong: rgb(0.90, 0.30, 0.30),
        weight: .heavy)
}

/// A sticker: white die-cut border, small drop shadow, a little tilt.
private struct StickerView<Content: View>: View {
    var color: Color
    var tilt: Double = 0
    @ViewBuilder var content: () -> Content
    var body: some View {
        VStack(alignment: .leading, spacing: 6) { content() }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 18).fill(color))
            .padding(5)
            .background(RoundedRectangle(cornerRadius: 22).fill(.white)
                .shadow(color: .black.opacity(0.25), radius: 3, x: 1, y: 3))
            .rotationEffect(.degrees(tilt))
    }
}

private struct Example28: View {
    var body: some View {
        SampleScreen(tabBar: SampleTabBar(active: Sticker.colors[0], inactive: Sticker.ink.opacity(0.4), background: rgb(0.96, 0.93, 0.88))) {
            Sticker.kraft
        } content: {
            SampleTag(text: "Example 28 · Sticker book", color: Sticker.ink)
            HStack {
                Text(Real.handle).font(.system(.subheadline, design: .rounded).weight(.heavy))
                    .padding(.horizontal, 12).padding(.vertical, 6)
                    .background(Capsule().fill(.white))
                    .rotationEffect(.degrees(-3))
                Spacer()
                Text("🔥 " + Real.streak).font(.system(.caption, design: .rounded).weight(.heavy))
                    .padding(.horizontal, 12).padding(.vertical, 8)
                    .background(Capsule().fill(Sticker.colors[2]))
                    .padding(4).background(Capsule().fill(.white))
                    .shadow(color: .black.opacity(0.2), radius: 2, y: 2)
                    .rotationEffect(.degrees(5))
            }
            StickerView(color: .white, tilt: -1) {
                Text(Real.greeting).font(.system(.title2, design: .rounded).weight(.black))
                Text(Real.tagline).font(.system(.subheadline, design: .rounded)).opacity(0.65)
                Text(Real.level).font(.system(.caption, design: .rounded).weight(.bold)).foregroundStyle(Sticker.colors[1])
            }

            StickerView(color: Sticker.colors[0], tilt: 1.5) {
                Text(Real.quickTitle).font(.system(.title, design: .rounded).weight(.black))
                Text(Real.quickLine).font(.system(.headline, design: .rounded))
                Text(Real.quickInfo).font(.system(.caption, design: .rounded).weight(.semibold)).opacity(0.9)
                Text("Play ▶").font(.system(.headline, design: .rounded).weight(.black)).foregroundStyle(Sticker.colors[0])
                    .frame(maxWidth: .infinity).padding(.vertical, 12)
                    .background(Capsule().fill(.white))
                    .padding(.top, 4)
            }
            .foregroundStyle(.white)

            HStack(spacing: 14) {
                StickerView(color: Sticker.colors[1], tilt: -3) {
                    Label("Create room", systemImage: "plus").font(.system(.subheadline, design: .rounded).weight(.black))
                }
                StickerView(color: Sticker.colors[3], tilt: 2.5) {
                    Label("Join room", systemImage: "number").font(.system(.subheadline, design: .rounded).weight(.black))
                }
            }
            .foregroundStyle(.white)

            StickerView(color: Sticker.colors[2], tilt: -1) {
                Text("Up next").font(.system(.caption, design: .rounded).weight(.black))
                HStack {
                    Image(systemName: "trophy.fill")
                    VStack(alignment: .leading) {
                        Text(Real.tournament).font(.system(.headline, design: .rounded).weight(.black))
                        Text(Real.tournamentInfo).font(.system(.caption, design: .rounded).weight(.semibold))
                    }
                    Spacer()
                    Text("Open").font(.system(.caption, design: .rounded).weight(.black))
                }
            }
        }
        .foregroundStyle(Sticker.ink)
    }
}

// MARK: - Example 29 · Dark glass

private enum DarkGlass {
    static let orange = rgb(1.0, 0.58, 0.20)
    static let theme = SampleTheme(
        name: "Example 29 · Dark glass", ink: .white, muted: .white.opacity(0.6), card: .clear, radius: 24,
        accent: orange, right: rgb(0.20, 0.75, 0.45), wrong: rgb(0.95, 0.30, 0.35), glass: true, dark: true)
}

private struct DarkGlassBackdrop: View {
    var body: some View {
        MeshGradient(width: 3, height: 3, points: [
            [0, 0], [0.5, 0], [1, 0],
            [0, 0.5], [0.4, 0.55], [1, 0.5],
            [0, 1], [0.5, 1], [1, 1]
        ], colors: [
            rgb(0.05, 0.05, 0.12), rgb(0.15, 0.08, 0.30), rgb(0.05, 0.05, 0.12),
            rgb(0.10, 0.20, 0.45), rgb(0.40, 0.15, 0.45), rgb(0.60, 0.25, 0.15),
            rgb(0.03, 0.03, 0.08), rgb(0.08, 0.10, 0.25), rgb(0.05, 0.05, 0.12)
        ])
    }
}

private struct Example29: View {
    var body: some View {
        ZStack(alignment: .bottom) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    SampleTag(text: "Example 29 · Dark glass", color: .white)
                    GlassEffectContainer(spacing: 10) {
                        HStack(spacing: 10) {
                            HStack(spacing: 10) {
                                Text("SA").font(.subheadline.weight(.bold)).frame(width: 36, height: 36)
                                    .background(Circle().fill(.white.opacity(0.15)))
                                VStack(alignment: .leading, spacing: 0) {
                                    Text(Real.handle).font(.subheadline.weight(.semibold))
                                    Text(Real.level).font(.caption).opacity(0.7)
                                }
                            }
                            .padding(.leading, 6).padding(.trailing, 14).padding(.vertical, 6)
                            .glassEffect()
                            Spacer()
                            Label(Real.streak, systemImage: "flame.fill").font(.caption.weight(.semibold))
                                .padding(.horizontal, 12).padding(.vertical, 10)
                                .glassEffect(.regular.tint(DarkGlass.orange.opacity(0.4)))
                        }
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(Real.greeting).font(.largeTitle.weight(.bold))
                        Text(Real.tagline).font(.headline).opacity(0.7)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text(Real.quickTitle).font(.title2.weight(.bold))
                        Text(Real.quickLine).font(.headline)
                        Text(Real.quickInfo).font(.caption).opacity(0.7)
                        Button {} label: {
                            Label("Play", systemImage: "play.fill").font(.headline)
                                .frame(maxWidth: .infinity).padding(.vertical, 6)
                        }
                        .buttonStyle(.glassProminent)
                        .tint(DarkGlass.orange)
                        .padding(.top, 6)
                    }
                    .padding(20)
                    .glassEffect(in: .rect(cornerRadius: 28))

                    Text(Real.circle).font(.headline)
                    HStack(spacing: 12) {
                        Button {} label: { Label("Create room", systemImage: "plus").frame(maxWidth: .infinity) }
                            .buttonStyle(.glass)
                        Button {} label: { Label("Join room", systemImage: "number").frame(maxWidth: .infinity) }
                            .buttonStyle(.glass)
                    }
                    .controlSize(.large)

                    HStack(spacing: 12) {
                        Image(systemName: "trophy.fill").foregroundStyle(DarkGlass.orange)
                        VStack(alignment: .leading) {
                            Text(Real.tournament).font(.subheadline.weight(.semibold))
                            Text(Real.tournamentInfo).font(.caption).opacity(0.7)
                        }
                        Spacer()
                        Text("Open").font(.caption.weight(.bold)).foregroundStyle(.white)
                            .padding(.horizontal, 10).padding(.vertical, 5)
                            .background(Capsule().fill(DarkGlass.orange))
                    }
                    .padding(16)
                    .glassEffect(in: .rect(cornerRadius: 20))
                }
                .foregroundStyle(.white)
                .padding(20)
                .padding(.bottom, 90)
            }

            GlassEffectContainer {
                HStack(spacing: 30) {
                    ForEach(Array(Real.tabs.enumerated()), id: \.offset) { index, tab in
                        VStack(spacing: 2) {
                            Image(systemName: tab.icon).font(.title3)
                            Text(tab.title).font(.caption2)
                        }
                        .foregroundStyle(index == 0 ? DarkGlass.orange : .white.opacity(0.7))
                    }
                }
                .padding(.horizontal, 24).padding(.vertical, 12)
                .glassEffect()
            }
            .padding(.bottom, 8)
        }
        .background(DarkGlassBackdrop().ignoresSafeArea())
    }
}

// MARK: - Example 30 · Warm minimal

private enum Warm {
    static let cream = rgb(0.97, 0.95, 0.91)
    static let terracotta = rgb(0.80, 0.42, 0.30)
    static let sage = rgb(0.58, 0.66, 0.55)
    static let ink = rgb(0.22, 0.19, 0.17)
    static let line = rgb(0.88, 0.84, 0.78)

    static let theme = SampleTheme(
        name: "Example 30 · Warm minimal", ink: ink, muted: ink.opacity(0.5), card: .white, border: line,
        borderWidth: 1, radius: 16, accent: terracotta, right: sage, wrong: rgb(0.78, 0.30, 0.25),
        design: .default, weight: .medium)
}

private struct Example30: View {
    var body: some View {
        SampleScreen(tabBar: SampleTabBar(active: Warm.terracotta, inactive: Warm.ink.opacity(0.3), background: Warm.cream,
                                          line: Warm.line, design: .default)) {
            Warm.cream
        } content: {
            SampleTag(text: "Example 30 · Warm minimal", color: Warm.ink)
            HStack {
                Text(Real.handle).font(.subheadline.weight(.medium))
                Text("·").opacity(0.4)
                Text(Real.level).font(.subheadline).opacity(0.6)
                Spacer()
                Circle().fill(Warm.terracotta).frame(width: 6)
                Text(Real.streak).font(.caption.weight(.medium)).opacity(0.7)
            }
            VStack(alignment: .leading, spacing: 8) {
                Text(Real.greeting).font(.system(size: 34, weight: .light))
                Text(Real.tagline).font(.body).opacity(0.55)
            }
            .padding(.vertical, 10)

            VStack(alignment: .leading, spacing: 10) {
                Text(Real.quickTitle.uppercased()).font(.caption.weight(.semibold)).kerning(1.5).foregroundStyle(Warm.terracotta)
                Text(Real.quickLine).font(.title2.weight(.regular))
                Text(Real.quickInfo).font(.subheadline).opacity(0.55)
                HStack {
                    Text("Play").font(.headline.weight(.medium))
                    Spacer()
                    Image(systemName: "arrow.right")
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 20).padding(.vertical, 16)
                .background(Capsule().fill(Warm.terracotta))
                .padding(.top, 6)
            }
            .padding(22)
            .background(RoundedRectangle(cornerRadius: 22).fill(.white))
            .overlay(RoundedRectangle(cornerRadius: 22).stroke(Warm.line, lineWidth: 1))

            Text(Real.circle).font(.subheadline.weight(.medium)).opacity(0.6)
            HStack(spacing: 12) {
                warmButton("Create room")
                warmButton("Join room")
            }

            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("Up next").font(.subheadline.weight(.medium)).opacity(0.6)
                    Spacer()
                    Text("Tournaments →").font(.subheadline).foregroundStyle(Warm.terracotta)
                }
                .padding(.bottom, 12)
                Rectangle().fill(Warm.line).frame(height: 1)
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(Real.tournament).font(.headline.weight(.medium))
                        Text(Real.tournamentInfo).font(.subheadline).opacity(0.55)
                    }
                    Spacer()
                    Text("Open").font(.caption.weight(.semibold)).foregroundStyle(Warm.sage)
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background(Capsule().fill(Warm.sage.opacity(0.15)))
                }
                .padding(.vertical, 14)
                Rectangle().fill(Warm.line).frame(height: 1)
            }
        }
        .foregroundStyle(Warm.ink)
    }

    private func warmButton(_ title: String) -> some View {
        Text(title)
            .font(.subheadline.weight(.medium))
            .frame(maxWidth: .infinity).padding(.vertical, 14)
            .background(Capsule().fill(.white))
            .overlay(Capsule().stroke(Warm.line, lineWidth: 1))
    }
}

// MARK: - Previews

#Preview("19 · Candy pop") { Example19() }
#Preview("19 · Candy question") { QuizSample(t: Candy.theme) { Candy.bg } }
#Preview("20 · Monochrome ink") { Example20() }
#Preview("20 · Ink question") { QuizSample(t: Ink.theme) { Color.white } }
#Preview("21 · Forest calm") { Example21() }
#Preview("21 · Forest question") { QuizSample(t: Forest.theme) { Forest.bg } }
#Preview("22 · Comic book") { Example22() }
#Preview("22 · Comic question") { QuizSample(t: Comic.theme) { Halftone() } }
#Preview("23 · Chalkboard") { Example23() }
#Preview("23 · Chalk question") { QuizSample(t: Chalk.theme) { Chalk.board } }
#Preview("24 · Midnight gold") { Example24() }
#Preview("24 · Gold question") { QuizSample(t: Gold.theme) { Gold.bg } }
#Preview("25 · Ocean wave") { Example25() }
#Preview("25 · Ocean question") { QuizSample(t: Ocean.theme) { OceanBackground() } }
#Preview("26 · Paper cut") { Example26() }
#Preview("26 · Paper question") { QuizSample(t: PaperCut.theme) { PaperCut.bg } }
#Preview("27 · Terminal") { Example27() }
#Preview("27 · Terminal question") { QuizSample(t: Terminal.theme) { Terminal.bg } }
#Preview("28 · Sticker book") { Example28() }
#Preview("28 · Sticker question") { QuizSample(t: Sticker.theme) { Sticker.kraft } }
#Preview("29 · Dark glass") { Example29() }
#Preview("29 · Dark glass question") { QuizSample(t: DarkGlass.theme) { DarkGlassBackdrop() } }
#Preview("30 · Warm minimal") { Example30() }
#Preview("30 · Warm question") { QuizSample(t: Warm.theme) { Warm.cream } }

// MARK: - Improved favourites (24b · 25b · 29b)
// Same real Home content, polished: clearer hierarchy, section headers like the real app,
// info line split into chips, a little tab indicator, and fixes from the first versions.

/// Tab bar with a small indicator above the selected tab.
struct IndicatorTabBar: View {
    var active: Color
    var inactive: Color
    var background: Color
    var line: Color = .clear
    var design: Font.Design = .rounded

    var body: some View {
        HStack {
            ForEach(Array(Real.tabs.enumerated()), id: \.offset) { index, tab in
                VStack(spacing: 4) {
                    Capsule().fill(index == 0 ? active : .clear).frame(width: 22, height: 3)
                    Image(systemName: tab.icon).font(.title3)
                    Text(tab.title).font(.system(.caption2, design: design).weight(.semibold))
                }
                .foregroundStyle(index == 0 ? active : inactive)
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.bottom, 4)
        .background(background.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) { Rectangle().fill(line).frame(height: 1) }
    }
}

/// "5 questions · 2–4 curious minds · ~3 min" as three small chips (same words as the real card).
struct QuickInfoChips: View {
    var text: Color
    var fill: Color
    var font: Font.Design = .rounded

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 6) { first; second; third }
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) { first; second }
                third
            }
        }
    }

    private var first: some View { chip("questionmark.circle.fill", "5 questions") }
    private var second: some View { chip("person.2.fill", "2–4 curious minds") }
    private var third: some View { chip("clock.fill", "~3 min") }

    private func chip(_ icon: String, _ title: String) -> some View {
        Label(title, systemImage: icon)
            .font(.system(.caption2, design: font).weight(.semibold))
            .lineLimit(1)
            .fixedSize()
            .foregroundStyle(text)
            .padding(.horizontal, 8).padding(.vertical, 5)
            .background(Capsule().fill(fill))
    }
}

/// Section title with an optional link on the right, like DashboardView's SectionHeader.
struct SampleSectionHeader: View {
    let title: String
    var trailing: String? = nil
    var color: Color
    var accent: Color
    var font: Font

    var body: some View {
        HStack {
            Text(title).font(font).foregroundStyle(color)
            Spacer()
            if let trailing {
                Text(trailing).font(.subheadline.weight(.semibold)).foregroundStyle(accent)
            }
        }
    }
}

// MARK: Example 29b · Dark glass, improved

private struct Example29b: View {
    private let orange = DarkGlass.orange

    var body: some View {
        ZStack(alignment: .bottom) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    SampleTag(text: "Example 29b · Dark glass (improved)", color: .white)
                    header
                    VStack(alignment: .leading, spacing: 6) {
                        Text(Real.greeting).font(.system(size: 36, weight: .bold))
                        Text(Real.tagline).font(.headline.weight(.regular)).foregroundStyle(.white.opacity(0.75))
                    }
                    quickPlay
                    SampleSectionHeader(title: Real.circle, color: .white, accent: orange, font: .headline)
                    HStack(spacing: 12) {
                        roomTile("Create room", "plus")
                        roomTile("Join room", "number")
                    }
                    SampleSectionHeader(title: "Up next", trailing: "Tournaments →", color: .white,
                                        accent: orange, font: .headline)
                    tournamentRow
                }
                .foregroundStyle(.white)
                .padding(20)
                .padding(.bottom, 96)
            }
            tabBar
        }
        .background(DarkGlassBackdrop().ignoresSafeArea())
        .preferredColorScheme(.dark)      // glass reads darker and text stays crisp
    }

    private var header: some View {
        GlassEffectContainer(spacing: 10) {
            HStack(spacing: 10) {
                HStack(spacing: 10) {
                    Text("SA").font(.subheadline.weight(.bold))
                        .frame(width: 38, height: 38)
                        .background(Circle().fill(.white.opacity(0.12)))
                        .overlay(Circle().stroke(AngularGradient(colors: [orange, .pink, orange], center: .center),
                                                 lineWidth: 2.5))
                    VStack(alignment: .leading, spacing: 0) {
                        Text(Real.handle).font(.subheadline.weight(.semibold))
                        Text(Real.level).font(.caption).foregroundStyle(.white.opacity(0.7))
                    }
                }
                .padding(.leading, 5).padding(.trailing, 14).padding(.vertical, 5)
                .glassEffect()
                Spacer()
                Label(Real.streak, systemImage: "flame.fill")
                    .font(.caption.weight(.bold))
                    .padding(.horizontal, 12).padding(.vertical, 10)
                    .glassEffect(.regular.tint(orange.opacity(0.45)))
            }
        }
    }

    private var quickPlay: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: "bolt.fill").font(.headline)
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(orange))
                Text(Real.quickTitle).font(.title2.weight(.bold))
            }
            Text(Real.quickLine).font(.title3.weight(.semibold))
            QuickInfoChips(text: .white.opacity(0.9), fill: .white.opacity(0.1), font: .default)
            Button {} label: {
                Label("Play", systemImage: "play.fill").font(.title3.weight(.bold))
                    .frame(maxWidth: .infinity).padding(.vertical, 8)
            }
            .buttonStyle(.glassProminent)
            .tint(orange)
            .padding(.top, 4)
        }
        .padding(22)
        .glassEffect(.regular.tint(orange.opacity(0.12)), in: .rect(cornerRadius: 30))
        .background {
            // Warm glow so the main action is the brightest thing on screen
            Circle().fill(orange.opacity(0.35)).frame(width: 220).blur(radius: 60).offset(x: 90, y: 40)
        }
    }

    private func roomTile(_ title: String, _ icon: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon).font(.headline)
                .frame(width: 34, height: 34)
                .background(Circle().fill(.white.opacity(0.15)))
            Text(title).font(.headline)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .glassEffect(in: .rect(cornerRadius: 22))
    }

    private var tournamentRow: some View {
        HStack(spacing: 12) {
            Image(systemName: "trophy.fill").foregroundStyle(orange)
                .frame(width: 40, height: 40)
                .background(Circle().fill(orange.opacity(0.18)))
            VStack(alignment: .leading, spacing: 2) {
                Text(Real.tournament).font(.subheadline.weight(.semibold))
                Text(Real.tournamentInfo).font(.caption).foregroundStyle(.white.opacity(0.7))
            }
            Spacer()
            Text("Open").font(.caption.weight(.bold))
                .padding(.horizontal, 10).padding(.vertical, 5)
                .background(Capsule().fill(orange))
        }
        .padding(14)
        .glassEffect(in: .rect(cornerRadius: 22))
    }

    private var tabBar: some View {
        GlassEffectContainer {
            HStack(spacing: 26) {
                ForEach(Array(Real.tabs.enumerated()), id: \.offset) { index, tab in
                    VStack(spacing: 2) {
                        Image(systemName: tab.icon).font(.title3)
                        Text(tab.title).font(.caption2.weight(.semibold))
                    }
                    .foregroundStyle(index == 0 ? orange : .white.opacity(0.75))
                    .padding(.horizontal, index == 0 ? 12 : 0).padding(.vertical, index == 0 ? 6 : 0)
                    .background(Capsule().fill(index == 0 ? Color.white.opacity(0.12) : .clear))
                }
            }
            .padding(.horizontal, 18).padding(.vertical, 10)
            .glassEffect()
        }
        .padding(.bottom, 8)
    }
}

// MARK: Example 25b · Ocean wave, improved

private struct Example25b: View {
    private let body2 = rgb(0.96, 0.99, 1.00)

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 0) {
                    hero
                    VStack(alignment: .leading, spacing: 20) {
                        quickPlay.padding(.top, -64)
                        SampleSectionHeader(title: Real.circle, color: Ocean.deep, accent: Ocean.aqua,
                                            font: .system(.headline, design: .rounded).weight(.bold))
                        HStack(spacing: 12) {
                            roomButton("Create room", "plus")
                            roomButton("Join room", "number")
                        }
                        SampleSectionHeader(title: "Up next", trailing: "Tournaments →", color: Ocean.deep,
                                            accent: Ocean.aqua, font: .system(.headline, design: .rounded).weight(.bold))
                        tournamentRow
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 24)
                }
            }
            .ignoresSafeArea(edges: .top)
            IndicatorTabBar(active: Ocean.aqua, inactive: Ocean.deep.opacity(0.35), background: .white,
                            line: Ocean.aqua.opacity(0.15))
        }
        .background(body2.ignoresSafeArea())
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 16) {
            SampleTag(text: "Example 25b · Ocean wave (improved)", color: .white)
            HStack(spacing: 10) {
                Text("SA").font(.system(.subheadline, design: .rounded).weight(.bold)).foregroundStyle(Ocean.deep)
                    .frame(width: 44, height: 44).background(Circle().fill(.white))
                VStack(alignment: .leading, spacing: 1) {
                    Text(Real.handle).font(.system(.subheadline, design: .rounded).weight(.bold))
                    Text(Real.level).font(.system(.caption, design: .rounded)).opacity(0.8)
                }
                Spacer()
                Label(Real.streak, systemImage: "flame.fill")
                    .font(.system(.caption, design: .rounded).weight(.bold))
                    .padding(.horizontal, 10).padding(.vertical, 7)
                    .background(Capsule().fill(.white.opacity(0.22)))
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(Real.greeting).font(.system(.largeTitle, design: .rounded).weight(.bold))
                Text(Real.tagline).font(.system(.subheadline, design: .rounded)).opacity(0.85)
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 20)
        .padding(.top, 62)
        .padding(.bottom, 100)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            ZStack {
                LinearGradient(colors: [Ocean.aqua, Ocean.deep], startPoint: .topLeading, endPoint: .bottomTrailing)
                // Bubbles
                Circle().stroke(.white.opacity(0.16), lineWidth: 2).frame(width: 110).offset(x: 170, y: 60)
                Circle().stroke(.white.opacity(0.14), lineWidth: 2).frame(width: 36).offset(x: 90, y: 75)
                Circle().fill(.white.opacity(0.10)).frame(width: 16).offset(x: -150, y: 85)
            }
        }
        .overlay(alignment: .bottom) {
            ZStack(alignment: .bottom) {
                Wave(amplitude: 10, phase: 1.2).fill(.white.opacity(0.25)).frame(height: 46)
                Wave(amplitude: 9).fill(body2).frame(height: 34)
            }
        }
    }

    private var quickPlay: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(Real.quickTitle).font(.system(.title3, design: .rounded).weight(.heavy)).foregroundStyle(Ocean.deep)
                Spacer()
                Image(systemName: "drop.fill").foregroundStyle(Ocean.aqua.opacity(0.35)).font(.title2)
            }
            Text(Real.quickLine).font(.system(.headline, design: .rounded)).foregroundStyle(Ocean.deep)
            QuickInfoChips(text: Ocean.deep, fill: Ocean.aqua.opacity(0.12))
            Label("Play", systemImage: "play.fill")
                .font(.system(.headline, design: .rounded).weight(.bold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity).padding(.vertical, 15)
                .background(Capsule().fill(LinearGradient(colors: [Ocean.aqua, Ocean.deep],
                                                          startPoint: .leading, endPoint: .trailing)))
                .shadow(color: Ocean.aqua.opacity(0.4), radius: 10, y: 6)
                .padding(.top, 4)
        }
        .padding(20)
        .background(RoundedRectangle(cornerRadius: 26).fill(.white)
            .shadow(color: Ocean.deep.opacity(0.15), radius: 18, y: 10))
    }

    private func roomButton(_ title: String, _ icon: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon).font(.subheadline.weight(.bold)).foregroundStyle(.white)
                .frame(width: 32, height: 32).background(Circle().fill(Ocean.aqua))
            Text(title).font(.system(.subheadline, design: .rounded).weight(.bold)).foregroundStyle(Ocean.deep)
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 18).fill(.white)
            .shadow(color: Ocean.aqua.opacity(0.15), radius: 8, y: 4))
    }

    private var tournamentRow: some View {
        HStack(spacing: 12) {
            Image(systemName: "trophy.fill").foregroundStyle(Ocean.coral)
                .frame(width: 42, height: 42).background(Circle().fill(Ocean.coral.opacity(0.15)))
            VStack(alignment: .leading, spacing: 2) {
                Text(Real.tournament).font(.system(.subheadline, design: .rounded).weight(.bold)).foregroundStyle(Ocean.deep)
                Text(Real.tournamentInfo).font(.system(.caption, design: .rounded)).foregroundStyle(Ocean.deep.opacity(0.6))
            }
            Spacer()
            Text("Open").font(.system(.caption, design: .rounded).weight(.bold)).foregroundStyle(.white)
                .padding(.horizontal, 10).padding(.vertical, 5)
                .background(Capsule().fill(Ocean.aqua))
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 20).fill(.white)
            .shadow(color: Ocean.aqua.opacity(0.15), radius: 10, y: 4))
    }
}

// MARK: Example 24b · Midnight gold, improved

/// Faint gold dust over the night sky.
private struct GoldDust: View {
    var body: some View {
        Canvas { context, size in
            var seed: UInt64 = 7
            func next() -> Double {
                seed = seed &* 6364136223846793005 &+ 1442695040888963407
                return Double(seed >> 33) / Double(1 << 31)
            }
            for _ in 0..<70 {
                let r = 0.6 + next() * 1.6
                let rect = CGRect(x: next() * size.width, y: next() * size.height * 0.7, width: r, height: r)
                context.fill(Path(ellipseIn: rect), with: .color(Gold.gold.opacity(0.15 + next() * 0.45)))
            }
        }
        .background(RadialGradient(colors: [rgb(0.13, 0.17, 0.34), Gold.bg], center: .top, startRadius: 10, endRadius: 520))
    }
}

private struct Example24b: View {
    private let goldGradient = LinearGradient(colors: [rgb(0.99, 0.88, 0.60), Gold.gold, rgb(0.72, 0.55, 0.25)],
                                              startPoint: .top, endPoint: .bottom)

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    SampleTag(text: "Example 24b · Midnight gold (improved)", color: Gold.cream)
                    header
                    VStack(alignment: .leading, spacing: 8) {
                        Text(Real.greeting).font(.system(size: 36, weight: .medium, design: .serif))
                        Text(Real.tagline).font(.system(.subheadline, design: .serif)).italic().opacity(0.7)
                    }
                    divider
                    quickPlay
                    SampleSectionHeader(title: Real.circle.uppercased(), color: Gold.gold, accent: Gold.gold,
                                        font: .system(.caption, design: .serif).weight(.bold))
                    HStack(spacing: 12) {
                        goldButton("Create room", "plus")
                        goldButton("Join room", "number")
                    }
                    SampleSectionHeader(title: "UP NEXT", trailing: "Tournaments →", color: Gold.gold, accent: Gold.gold,
                                        font: .system(.caption, design: .serif).weight(.bold))
                    tournamentRow
                }
                .foregroundStyle(Gold.cream)
                .padding(20)
            }
            IndicatorTabBar(active: Gold.gold, inactive: Gold.cream.opacity(0.4), background: Gold.bg,
                            line: Gold.gold.opacity(0.25), design: .serif)
        }
        .background(GoldDust().ignoresSafeArea())
    }

    private var header: some View {
        HStack(spacing: 12) {
            Text("SA").font(.system(.subheadline, design: .serif).weight(.bold)).foregroundStyle(Gold.gold)
                .frame(width: 46, height: 46)
                .background(Circle().fill(Gold.panel))
                .overlay(Circle().stroke(goldGradient, lineWidth: 2))
            VStack(alignment: .leading, spacing: 1) {
                Text(Real.handle).font(.system(.subheadline, design: .serif).weight(.semibold))
                Text(Real.level).font(.system(.caption, design: .serif)).foregroundStyle(Gold.gold)
            }
            Spacer()
            Label(Real.streak, systemImage: "flame.fill")
                .font(.system(.caption, design: .serif).weight(.semibold))
                .foregroundStyle(Gold.gold)
                .padding(.horizontal, 10).padding(.vertical, 6)
                .overlay(Capsule().stroke(Gold.gold.opacity(0.6), lineWidth: 1))
        }
    }

    private var divider: some View {
        HStack(spacing: 10) {
            Rectangle().fill(Gold.gold.opacity(0.35)).frame(height: 1)
            Image(systemName: "diamond.fill").font(.system(size: 7)).foregroundStyle(Gold.gold)
            Rectangle().fill(Gold.gold.opacity(0.35)).frame(height: 1)
        }
    }

    private var quickPlay: some View {
        VStack(spacing: 12) {
            HStack(spacing: 6) {
                Image(systemName: "laurel.leading")
                Image(systemName: "sparkles").font(.title3)
                Image(systemName: "laurel.trailing")
            }
            .font(.title)
            .foregroundStyle(goldGradient)
            Text(Real.quickTitle.uppercased()).font(.system(.caption, design: .serif).weight(.bold)).kerning(3)
                .foregroundStyle(Gold.gold)
            Text(Real.quickLine).font(.system(.title2, design: .serif).weight(.medium))
            QuickInfoChips(text: Gold.cream.opacity(0.85), fill: Gold.gold.opacity(0.12), font: .serif)
            Text("Play")
                .font(.system(.headline, design: .serif).weight(.bold))
                .foregroundStyle(Gold.bg)
                .frame(maxWidth: .infinity).padding(.vertical, 15)
                .background(Capsule().fill(goldGradient))
                .overlay(Capsule().stroke(.white.opacity(0.35), lineWidth: 1).padding(1))
                .shadow(color: Gold.gold.opacity(0.45), radius: 14, y: 4)
                .padding(.top, 4)
        }
        .multilineTextAlignment(.center)
        .padding(22)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 22)
            .fill(LinearGradient(colors: [rgb(0.12, 0.16, 0.30), Gold.panel], startPoint: .top, endPoint: .bottom)))
        .overlay(RoundedRectangle(cornerRadius: 22)
            .stroke(LinearGradient(colors: [Gold.gold.opacity(0.9), Gold.gold.opacity(0.15)],
                                   startPoint: .top, endPoint: .bottom), lineWidth: 1.2))
    }

    private func goldButton(_ title: String, _ icon: String) -> some View {
        Label(title, systemImage: icon)
            .font(.system(.subheadline, design: .serif).weight(.semibold))
            .foregroundStyle(Gold.gold)
            .frame(maxWidth: .infinity).padding(.vertical, 14)
            .background(Capsule().fill(Gold.panel.opacity(0.7)))
            .overlay(Capsule().stroke(Gold.gold.opacity(0.55), lineWidth: 1))
    }

    private var tournamentRow: some View {
        HStack(spacing: 12) {
            Image(systemName: "trophy.fill").foregroundStyle(Gold.bg)
                .frame(width: 40, height: 40).background(Circle().fill(goldGradient))
            VStack(alignment: .leading, spacing: 2) {
                Text(Real.tournament).font(.system(.headline, design: .serif).weight(.semibold))
                Text(Real.tournamentInfo).font(.system(.caption, design: .serif)).opacity(0.65)
            }
            Spacer()
            Text("Open").font(.system(.caption, design: .serif).weight(.bold)).foregroundStyle(Gold.bg)
                .padding(.horizontal, 10).padding(.vertical, 5)
                .background(Capsule().fill(Gold.gold))
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 16).fill(Gold.panel.opacity(0.8)))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Gold.gold.opacity(0.3), lineWidth: 1))
    }
}

#Preview("24b · Midnight gold (improved)") { Example24b() }
#Preview("25b · Ocean wave (improved)") { Example25b() }
#Preview("29b · Dark glass (improved)") { Example29b() }
#Preview("29b · Dark glass question") {
    QuizSample(t: DarkGlass.theme) { DarkGlassBackdrop() }.preferredColorScheme(.dark)
}

#endif
