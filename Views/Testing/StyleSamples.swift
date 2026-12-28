//
//  StyleSamples.swift
//  BrainTrace
//
//  TEMPORARY: design samples for the new game-style look, shown as previews
//  only. Delete once the look is decided.
//
//  Example 1 – bright blue + orange, chunky buttons (the saved baseline)
//  Example 2 – + progress: XP bar, daily goal, week streak
//  Example 3 – + personality: bold blue background, shapes, mascot badge
//  Example 4 – + colour & people: colourful subjects, live rooms, tab bar
//  Example 5 – mix of 3 + 4
//  Example 6 – Example 5 with fixes: new mascot, shorter hero, stat pills,
//              honest subjects (only Logic playable), one main button
//

import SwiftUI

// MARK: - Example 1 palette (bright blue)

private enum S {
    static let blue = Color(red: 0.12, green: 0.48, blue: 1.00)
    static let blueDark = Color(red: 0.05, green: 0.33, blue: 0.78)
    static let orange = Color(red: 1.00, green: 0.54, blue: 0.12)
    static let orangeDark = Color(red: 0.82, green: 0.38, blue: 0.02)
    static let tint = Color(red: 0.92, green: 0.96, blue: 1.00)
    static let right = Color(red: 0.16, green: 0.73, blue: 0.38)
    static let rightDark = Color(red: 0.10, green: 0.55, blue: 0.27)
    static let wrong = Color(red: 0.93, green: 0.27, blue: 0.29)
    static let wrongDark = Color(red: 0.72, green: 0.16, blue: 0.19)
    static let ink = Color(red: 0.12, green: 0.11, blue: 0.16)
    static let line = Color(white: 0.88)
    static let pink = Color(red: 1.00, green: 0.36, blue: 0.60)
    static let purple = Color(red: 0.55, green: 0.36, blue: 0.96)
    static let teal = Color(red: 0.00, green: 0.72, blue: 0.70)
    static let yellow = Color(red: 1.00, green: 0.78, blue: 0.20)

    static func font(_ style: Font.TextStyle, _ weight: Font.Weight = .heavy) -> Font {
        .system(style, design: .rounded).weight(weight)
    }
}

/// Chunky button: solid colour with a darker block underneath.
private struct Chunky: View {
    let title: String
    var icon: String? = nil
    var fill: Color = S.blue
    var shadow: Color = S.blueDark
    var text: Color = .white
    var outlined = false

    var body: some View {
        HStack(spacing: 8) {
            if let icon { Image(systemName: icon) }
            Text(title)
        }
        .font(S.font(.headline))
        .textCase(.uppercase)
        .foregroundStyle(text)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .background(RoundedRectangle(cornerRadius: 16).fill(fill))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(outlined ? S.line : .clear, lineWidth: 2))
        .background(RoundedRectangle(cornerRadius: 16).fill(shadow).offset(y: 5))
        .padding(.bottom, 5)
    }
}

/// White card with a chunky grey edge.
private struct ChunkyCard<Content: View>: View {
    @ViewBuilder var content: () -> Content
    var body: some View {
        content()
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 20).fill(.white))
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(S.line, lineWidth: 2))
            .background(RoundedRectangle(cornerRadius: 20).fill(S.line).offset(y: 4))
            .padding(.bottom, 4)
    }
}

private struct TopStats: View {
    var onBlue = false
    var body: some View {
        HStack(spacing: 10) {
            Circle().fill(onBlue ? .white : S.blue)
                .frame(width: 40, height: 40)
                .overlay(Text("SA").font(S.font(.subheadline)).foregroundStyle(onBlue ? S.blue : .white))
            Text("Lv 3").font(S.font(.headline)).foregroundStyle(onBlue ? .white : S.ink)
            Spacer()
            Label("4", systemImage: "flame.fill").font(S.font(.headline))
                .foregroundStyle(onBlue ? S.yellow : S.orangeDark)
            Label("320", systemImage: "bolt.fill").font(S.font(.headline))
                .foregroundStyle(onBlue ? .white : S.blue)
        }
    }
}

private struct Tag: View {
    let text: String
    var color: Color = S.blue
    var body: some View {
        Text(text.uppercased()).font(S.font(.caption)).foregroundStyle(color)
    }
}

// MARK: - Example 1 · baseline

private struct Example1: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                TopStats()
                Tag(text: "Example 1 · baseline")
                playCard
                HStack(spacing: 12) {
                    Chunky(title: "Create room", fill: .white, shadow: S.line, text: S.blue, outlined: true)
                    Chunky(title: "Join room", fill: .white, shadow: S.line, text: S.blue, outlined: true)
                }
                Text("Which shape has three sides?").font(S.font(.title3)).foregroundStyle(S.ink)
                Chunky(title: "Triangle", icon: "checkmark", fill: S.right, shadow: S.rightDark)
                Chunky(title: "Square", icon: "xmark", fill: S.wrong, shadow: S.wrongDark)
                Chunky(title: "Circle", fill: .white, shadow: S.line, text: S.ink, outlined: true)
            }
            .padding(20)
        }
        .background(S.tint.ignoresSafeArea())
    }

    private var playCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Ready, Sayed?").font(S.font(.largeTitle, .black)).foregroundStyle(.white)
            Text("10 questions · about 5 min").font(S.font(.subheadline, .bold)).foregroundStyle(.white.opacity(0.85))
            Chunky(title: "Play", icon: "play.fill", fill: S.orange, shadow: S.orangeDark, text: S.ink)
        }
        .padding(20)
        .background(RoundedRectangle(cornerRadius: 24).fill(S.blue))
        .background(RoundedRectangle(cornerRadius: 24).fill(S.blueDark).offset(y: 6))
        .padding(.bottom, 6)
    }
}

// MARK: - Example 2 · progress & goals

private struct Example2: View {
    private let days = ["M", "T", "W", "T", "F", "S", "S"]
    private let done = [true, true, true, true, false, false, false]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                TopStats()
                Tag(text: "Example 2 · progress & goals")

                // Level bar
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Level 3").font(S.font(.headline)).foregroundStyle(S.ink)
                        Spacer()
                        Text("320 / 500 XP").font(S.font(.subheadline, .bold)).foregroundStyle(S.blue)
                    }
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(S.line)
                            Capsule().fill(S.orange).frame(width: geo.size.width * 0.64)
                            Capsule().fill(.white.opacity(0.35)).frame(width: geo.size.width * 0.60, height: 4)
                                .offset(x: 8, y: -3)
                        }
                    }
                    .frame(height: 18)
                }

                // Daily goal + week
                ChunkyCard {
                    HStack(spacing: 16) {
                        ZStack {
                            Circle().stroke(S.line, lineWidth: 10)
                            Circle().trim(from: 0, to: 0.66)
                                .stroke(S.right, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                                .rotationEffect(.degrees(-90))
                            Text("2/3").font(S.font(.headline)).foregroundStyle(S.ink)
                        }
                        .frame(width: 70, height: 70)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Daily goal").font(S.font(.headline)).foregroundStyle(S.ink)
                            Text("1 more match to keep your streak").font(S.font(.subheadline, .semibold))
                                .foregroundStyle(.secondary)
                        }
                    }
                    HStack {
                        ForEach(days.indices, id: \.self) { i in
                            VStack(spacing: 6) {
                                ZStack {
                                    Circle().fill(done[i] ? S.orange : S.line).frame(width: 34, height: 34)
                                    if done[i] {
                                        Image(systemName: "flame.fill").font(.footnote).foregroundStyle(.white)
                                    }
                                }
                                Text(days[i]).font(S.font(.caption)).foregroundStyle(i == 4 ? S.blue : .secondary)
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                    .padding(.top, 8)
                }

                Chunky(title: "Play", icon: "play.fill", fill: S.orange, shadow: S.orangeDark, text: S.ink)

                // Learning path
                Text("Logic path").font(S.font(.title3)).foregroundStyle(S.ink)
                VStack(spacing: 14) {
                    pathStep("checkmark", "Patterns", state: 2, x: -60)
                    pathStep("checkmark", "Shapes", state: 2, x: 30)
                    pathStep("star.fill", "Cause & effect", state: 1, x: 70)
                    pathStep("lock.fill", "Deduction", state: 0, x: 0)
                }
                .frame(maxWidth: .infinity)
            }
            .padding(20)
        }
        .background(S.tint.ignoresSafeArea())
    }

    /// state: 0 locked, 1 current, 2 done
    private func pathStep(_ icon: String, _ title: String, state: Int, x: CGFloat) -> some View {
        let fill = state == 2 ? S.right : state == 1 ? S.blue : S.line
        let shadow = state == 2 ? S.rightDark : state == 1 ? S.blueDark : Color(white: 0.75)
        return VStack(spacing: 4) {
            Image(systemName: icon)
                .font(.title2.weight(.heavy))
                .foregroundStyle(state == 0 ? Color(white: 0.6) : .white)
                .frame(width: 64, height: 58)
                .background(Ellipse().fill(fill))
                .background(Ellipse().fill(shadow).offset(y: 6))
                .padding(.bottom, 6)
            Text(title).font(S.font(.caption)).foregroundStyle(state == 0 ? .secondary : S.ink)
        }
        .offset(x: x)
    }
}

// MARK: - Example 3 · personality (bold background + mascot)

private struct Example3: View {
    var body: some View {
        ZStack {
            S.blue.ignoresSafeArea()
            shapes

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    TopStats(onBlue: true)
                    Tag(text: "Example 3 · personality", color: .white)

                    // Mascot + speech bubble
                    HStack(alignment: .bottom, spacing: 12) {
                        ZStack {
                            Circle().fill(S.orange).frame(width: 96, height: 96)
                            Circle().fill(S.orangeDark).frame(width: 96, height: 96).offset(y: 5).zIndex(-1)
                            Image(systemName: "brain.fill")
                                .font(.system(size: 46, weight: .bold))
                                .foregroundStyle(.white)
                            // eyes
                            HStack(spacing: 14) {
                                Circle().fill(S.ink).frame(width: 9, height: 9)
                                Circle().fill(S.ink).frame(width: 9, height: 9)
                            }
                            .offset(y: 30)
                        }
                        Text("4 days in a row! Don't break it now 🔥")
                            .font(S.font(.headline, .bold))
                            .foregroundStyle(S.ink)
                            .padding(14)
                            .background(RoundedRectangle(cornerRadius: 18).fill(.white))
                            .padding(.bottom, 20)
                    }

                    Text("Ready, Sayed?")
                        .font(S.font(.largeTitle, .black))
                        .foregroundStyle(.white)

                    Chunky(title: "Play", icon: "play.fill", fill: S.orange, shadow: S.orangeDark, text: S.ink)
                    HStack(spacing: 12) {
                        Chunky(title: "Create room", fill: .white, shadow: S.blueDark, text: S.blue)
                        Chunky(title: "Join room", fill: .white, shadow: S.blueDark, text: S.blue)
                    }

                    // Question card on the blue
                    VStack(alignment: .leading, spacing: 12) {
                        Text("QUESTION 3 OF 10").font(S.font(.caption)).foregroundStyle(S.blue)
                        Text("Which shape has three sides?").font(S.font(.title3)).foregroundStyle(S.ink)
                        Chunky(title: "Triangle", icon: "checkmark", fill: S.right, shadow: S.rightDark)
                        Chunky(title: "Square", icon: "xmark", fill: S.wrong, shadow: S.wrongDark)
                    }
                    .padding(16)
                    .background(RoundedRectangle(cornerRadius: 24).fill(.white))
                    .background(RoundedRectangle(cornerRadius: 24).fill(S.blueDark).offset(y: 6))
                }
                .padding(20)
            }
        }
    }

    /// Faint floating shapes so the background isn't flat.
    private var shapes: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            ZStack {
                Image(systemName: "triangle.fill").font(.system(size: 120)).rotationEffect(.degrees(18))
                    .position(x: w * 0.9, y: h * 0.12)
                Image(systemName: "circle.fill").font(.system(size: 160))
                    .position(x: w * 0.05, y: h * 0.45)
                Image(systemName: "star.fill").font(.system(size: 90)).rotationEffect(.degrees(-15))
                    .position(x: w * 0.85, y: h * 0.62)
                Image(systemName: "square.fill").font(.system(size: 110)).rotationEffect(.degrees(30))
                    .position(x: w * 0.2, y: h * 0.92)
            }
            .foregroundStyle(.white.opacity(0.08))
        }
        .ignoresSafeArea()
    }
}

// MARK: - Example 4 · colour & people

private struct Example4: View {
    private struct Subject: Identifiable {
        let id = UUID(); let name: String; let icon: String; let color: Color; let progress: Double
    }
    private let subjects = [
        Subject(name: "Logic", icon: "puzzlepiece.fill", color: S.blue, progress: 0.6),
        Subject(name: "Science", icon: "atom", color: S.teal, progress: 0.3),
        Subject(name: "History", icon: "building.columns.fill", color: S.purple, progress: 0.1),
        Subject(name: "Maths", icon: "function", color: S.pink, progress: 0.45)
    ]

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    TopStats()
                    Tag(text: "Example 4 · colour & people")

                    Text("Pick a subject").font(S.font(.title2, .black)).foregroundStyle(S.ink)
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 14) {
                        ForEach(subjects) { subject in
                            VStack(alignment: .leading, spacing: 10) {
                                Image(systemName: subject.icon)
                                    .font(.system(size: 30, weight: .bold))
                                    .foregroundStyle(.white)
                                Text(subject.name).font(S.font(.headline)).foregroundStyle(.white)
                                GeometryReader { geo in
                                    ZStack(alignment: .leading) {
                                        Capsule().fill(.white.opacity(0.3))
                                        Capsule().fill(.white).frame(width: geo.size.width * subject.progress)
                                    }
                                }
                                .frame(height: 8)
                            }
                            .padding(16)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(RoundedRectangle(cornerRadius: 20).fill(subject.color))
                            .background(RoundedRectangle(cornerRadius: 20).fill(subject.color.opacity(0.6)).brightness(-0.25).offset(y: 5))
                            .padding(.bottom, 5)
                        }
                    }

                    Text("Live now").font(S.font(.title2, .black)).foregroundStyle(S.ink)
                    ChunkyCard {
                        HStack {
                            avatars
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Ali's room").font(S.font(.headline)).foregroundStyle(S.ink)
                                Text("Logic · 3/4 players").font(S.font(.subheadline, .semibold)).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text("JOIN")
                                .font(S.font(.subheadline))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 16).padding(.vertical, 10)
                                .background(Capsule().fill(S.orange))
                                .background(Capsule().fill(S.orangeDark).offset(y: 3))
                        }
                    }
                    Chunky(title: "Enter a code", icon: "number", fill: .white, shadow: S.line, text: S.blue, outlined: true)
                }
                .padding(20)
            }

            tabBar
        }
        .background(S.tint.ignoresSafeArea())
    }

    private var avatars: some View {
        HStack(spacing: -12) {
            ForEach(Array([S.pink, S.teal, S.purple].enumerated()), id: \.offset) { index, color in
                Circle().fill(color).frame(width: 36, height: 36)
                    .overlay(Text(["H", "A", "M"][index]).font(S.font(.caption)).foregroundStyle(.white))
                    .overlay(Circle().stroke(.white, lineWidth: 3))
            }
        }
    }

    private var tabBar: some View {
        HStack {
            tab("house.fill", "Home", on: true)
            tab("gamecontroller.fill", "Play", on: false)
            tab("trophy.fill", "Ranks", on: false)
            tab("person.fill", "Me", on: false)
        }
        .padding(.top, 10)
        .background(Color.white.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) { Rectangle().fill(S.line).frame(height: 2) }
    }

    private func tab(_ icon: String, _ title: String, on: Bool) -> some View {
        VStack(spacing: 4) {
            Image(systemName: icon).font(.title2.weight(.bold))
            Text(title).font(S.font(.caption))
        }
        .foregroundStyle(on ? S.blue : Color(white: 0.65))
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 14).fill(on ? S.tint : .clear).padding(.horizontal, 10))
    }
}

// MARK: - Example 5 · mix of 3 (personality) + 4 (colour & people)

/// BrainTrace's mascot: a round orange "brain buddy" with a face.
private struct Mascot: View {
    var size: CGFloat = 84

    var body: some View {
        ZStack {
            Circle().fill(S.orangeDark).offset(y: size * 0.06)
            Circle().fill(S.orange)
            // brain "hair"
            Image(systemName: "brain.fill")
                .font(.system(size: size * 0.36, weight: .bold))
                .foregroundStyle(.white.opacity(0.95))
                .offset(y: -size * 0.2)
            // eyes
            HStack(spacing: size * 0.14) { eye; eye }
                .offset(y: size * 0.1)
            // smile
            Circle()
                .trim(from: 0.1, to: 0.4)
                .stroke(S.ink, style: StrokeStyle(lineWidth: size * 0.04, lineCap: .round))
                .frame(width: size * 0.26, height: size * 0.26)
                .offset(y: size * 0.14)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private var eye: some View {
        ZStack {
            Ellipse().fill(.white).frame(width: size * 0.16, height: size * 0.19)
            Circle().fill(S.ink).frame(width: size * 0.08).offset(x: size * 0.015, y: size * 0.02)
        }
    }
}

/// Speech bubble with a small tail on the left.
private struct Bubble: View {
    let text: String
    var body: some View {
        Text(text)
            .font(S.font(.subheadline, .bold))
            .foregroundStyle(S.ink)
            .padding(.horizontal, 14).padding(.vertical, 12)
            .background(RoundedRectangle(cornerRadius: 16).fill(.white))
            .overlay(alignment: .leading) {
                Image(systemName: "arrowtriangle.left.fill")
                    .font(.system(size: 14))
                    .foregroundStyle(.white)
                    .offset(x: -10)
            }
    }
}

private struct Example5: View {
    private struct Subject: Identifiable {
        let id = UUID(); let name: String; let icon: String
        let color: Color; let dark: Color; let progress: Double; let detail: String
    }
    private let subjects = [
        Subject(name: "Logic", icon: "puzzlepiece.fill", color: S.blue,
                dark: S.blueDark, progress: 0.6, detail: "Level 3"),
        Subject(name: "Science", icon: "atom", color: S.teal,
                dark: Color(red: 0.00, green: 0.52, blue: 0.51), progress: 0.3, detail: "Level 2"),
        Subject(name: "History", icon: "building.columns.fill", color: S.purple,
                dark: Color(red: 0.38, green: 0.22, blue: 0.75), progress: 0.1, detail: "New"),
        Subject(name: "Maths", icon: "function", color: S.pink,
                dark: Color(red: 0.80, green: 0.20, blue: 0.43), progress: 0.45, detail: "Level 2")
    ]

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    hero
                    VStack(alignment: .leading, spacing: 22) {
                        subjectsSection
                        liveSection
                    }
                    .padding(20)
                    .padding(.top, 6)
                }
            }
            .ignoresSafeArea(edges: .top)
            tabBar
        }
        .background(S.tint.ignoresSafeArea())
    }

    // Blue top: stats, mascot, greeting, Play
    private var hero: some View {
        VStack(alignment: .leading, spacing: 18) {
            TopStats(onBlue: true)

            HStack(alignment: .center, spacing: 16) {
                Mascot()
                Bubble(text: "4 days in a row! Don't break it now 🔥")
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Ready, Sayed?")
                    .font(S.font(.largeTitle, .black))
                    .foregroundStyle(.white)
                Text("Daily goal: 2 of 3 matches")
                    .font(S.font(.subheadline, .bold))
                    .foregroundStyle(.white.opacity(0.85))
            }

            Chunky(title: "Play", icon: "play.fill", fill: S.orange, shadow: S.orangeDark, text: S.ink)
        }
        .padding(.horizontal, 20)
        .padding(.top, 70)
        .padding(.bottom, 28)
        .background {
            ZStack {
                S.blue
                heroShapes
            }
            .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: 32, bottomTrailingRadius: 32))
        }
    }

    private var heroShapes: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            ZStack {
                Image(systemName: "triangle.fill").font(.system(size: 110)).rotationEffect(.degrees(18))
                    .position(x: w * 0.92, y: h * 0.2)
                Image(systemName: "circle.fill").font(.system(size: 140))
                    .position(x: w * 0.02, y: h * 0.62)
                Image(systemName: "star.fill").font(.system(size: 70)).rotationEffect(.degrees(-15))
                    .position(x: w * 0.88, y: h * 0.78)
            }
            .foregroundStyle(.white.opacity(0.08))
        }
    }

    private var subjectsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Subjects").font(S.font(.title2, .black)).foregroundStyle(S.ink)
                Spacer()
                Text("See all").font(S.font(.subheadline)).foregroundStyle(S.blue)
            }
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)],
                      spacing: 12) {
                ForEach(subjects) { subjectTile($0) }
            }
        }
    }

    private func subjectTile(_ subject: Subject) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                Image(systemName: subject.icon)
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(.white.opacity(0.22)))
                Spacer()
                Text(subject.detail)
                    .font(S.font(.caption))
                    .foregroundStyle(subject.color)
                    .padding(.horizontal, 8).padding(.vertical, 4)
                    .background(Capsule().fill(.white))
            }
            Spacer(minLength: 14)
            Text(subject.name).font(S.font(.headline)).foregroundStyle(.white)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(subject.dark.opacity(0.55))
                    Capsule().fill(.white).frame(width: max(8, geo.size.width * subject.progress))
                }
            }
            .frame(height: 8)
            .padding(.top, 8)
        }
        .padding(14)
        .frame(height: 140)
        .background(RoundedRectangle(cornerRadius: 20).fill(subject.color))
        .background(RoundedRectangle(cornerRadius: 20).fill(subject.dark).offset(y: 5))
        .padding(.bottom, 5)
    }

    private var liveSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Circle().fill(S.wrong).frame(width: 10, height: 10)
                Text("Live now").font(S.font(.title2, .black)).foregroundStyle(S.ink)
            }
            ChunkyCard {
                HStack(spacing: 12) {
                    avatars
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Ali's room").font(S.font(.headline)).foregroundStyle(S.ink)
                        Text("Logic · 3/4 players").font(S.font(.subheadline, .semibold)).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text("JOIN")
                        .font(S.font(.subheadline))
                        .foregroundStyle(S.ink)
                        .padding(.horizontal, 16).padding(.vertical, 10)
                        .background(Capsule().fill(S.orange))
                        .background(Capsule().fill(S.orangeDark).offset(y: 3))
                }
            }
            HStack(spacing: 12) {
                Chunky(title: "Create", icon: "plus", fill: .white, shadow: S.line, text: S.blue, outlined: true)
                Chunky(title: "Code", icon: "number", fill: .white, shadow: S.line, text: S.blue, outlined: true)
            }
        }
    }

    private var avatars: some View {
        HStack(spacing: -12) {
            ForEach(Array([S.pink, S.teal, S.purple].enumerated()), id: \.offset) { index, color in
                Circle().fill(color).frame(width: 36, height: 36)
                    .overlay(Text(["H", "A", "M"][index]).font(S.font(.caption)).foregroundStyle(.white))
                    .overlay(Circle().stroke(.white, lineWidth: 3))
            }
        }
    }

    private var tabBar: some View {
        HStack {
            tab("house.fill", "Home", on: true)
            tab("gamecontroller.fill", "Play", on: false)
            tab("trophy.fill", "Ranks", on: false)
            tab("person.fill", "Me", on: false)
        }
        .padding(.top, 10)
        .background(Color.white.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) { Rectangle().fill(S.line).frame(height: 2) }
    }

    private func tab(_ icon: String, _ title: String, on: Bool) -> some View {
        VStack(spacing: 4) {
            Image(systemName: icon).font(.title2.weight(.bold))
            Text(title).font(S.font(.caption))
        }
        .foregroundStyle(on ? S.blue : Color(white: 0.65))
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 14).fill(on ? S.tint : .clear).padding(.horizontal, 10))
    }
}

// MARK: - Example 6 · Example 5 with the five fixes

/// Mascot v2: a soft blob character ("Sparky") with big eyes, cheeks and a
/// spark on top, instead of a brain icon used as hair.
private struct MascotV2: View {
    var size: CGFloat = 70

    var body: some View {
        ZStack {
            // body + darker base
            RoundedRectangle(cornerRadius: size * 0.42, style: .continuous)
                .fill(S.orangeDark)
                .offset(y: size * 0.06)
            RoundedRectangle(cornerRadius: size * 0.42, style: .continuous)
                .fill(LinearGradient(colors: [Color(red: 1, green: 0.66, blue: 0.25), S.orange],
                                     startPoint: .top, endPoint: .bottom))
            // shine
            Capsule().fill(.white.opacity(0.35))
                .frame(width: size * 0.22, height: size * 0.08)
                .rotationEffect(.degrees(-25))
                .offset(x: -size * 0.22, y: -size * 0.3)
            // eyes
            HStack(spacing: size * 0.12) { eye; eye }
                .offset(y: -size * 0.04)
            // cheeks
            HStack(spacing: size * 0.42) {
                Ellipse().fill(S.pink.opacity(0.55)).frame(width: size * 0.13, height: size * 0.08)
                Ellipse().fill(S.pink.opacity(0.55)).frame(width: size * 0.13, height: size * 0.08)
            }
            .offset(y: size * 0.13)
            // smile
            Circle()
                .trim(from: 0.08, to: 0.42)
                .stroke(S.ink, style: StrokeStyle(lineWidth: size * 0.045, lineCap: .round))
                .frame(width: size * 0.22, height: size * 0.22)
                .offset(y: size * 0.1)
            // spark on top
            Image(systemName: "sparkle")
                .font(.system(size: size * 0.3, weight: .heavy))
                .foregroundStyle(S.yellow)
                .shadow(color: S.orangeDark.opacity(0.4), radius: 0, x: 0, y: 2)
                .offset(x: size * 0.28, y: -size * 0.52)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private var eye: some View {
        ZStack {
            Ellipse().fill(.white).frame(width: size * 0.2, height: size * 0.25)
            Circle().fill(S.ink).frame(width: size * 0.12).offset(x: size * 0.02, y: size * 0.03)
            Circle().fill(.white).frame(width: size * 0.045).offset(x: size * 0.045, y: 0)
        }
    }
}

/// Small translucent pill for the top stats on blue.
private struct StatPill: View {
    let icon: String
    let value: String
    let color: Color
    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: icon).foregroundStyle(color)
            Text(value).foregroundStyle(.white)
        }
        .font(S.font(.subheadline))
        .padding(.horizontal, 12).padding(.vertical, 7)
        .background(Capsule().fill(.white.opacity(0.18)))
    }
}

private struct Example6: View {
    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    hero
                    VStack(alignment: .leading, spacing: 22) {
                        continueCard
                        moreSubjects
                        liveSection
                    }
                    .padding(20)
                }
            }
            .ignoresSafeArea(edges: .top)
            tabBar
        }
        .background(S.tint.ignoresSafeArea())
    }

    // Fix 2 + 3: shorter hero, stronger top row
    private var hero: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 10) {
                // avatar with level ring
                ZStack {
                    Circle().stroke(.white.opacity(0.25), lineWidth: 4)
                    Circle().trim(from: 0, to: 0.64)
                        .stroke(S.yellow, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Circle().fill(.white).padding(6)
                    Text("SA").font(S.font(.subheadline)).foregroundStyle(S.blue)
                }
                .frame(width: 48, height: 48)
                .overlay(alignment: .bottomTrailing) {
                    Text("3")
                        .font(S.font(.caption2))
                        .foregroundStyle(S.ink)
                        .frame(width: 20, height: 20)
                        .background(Circle().fill(S.yellow))
                        .overlay(Circle().stroke(S.blue, lineWidth: 2))
                        .offset(x: 3, y: 3)
                }
                Spacer()
                StatPill(icon: "flame.fill", value: "4", color: S.orange)
                StatPill(icon: "bolt.fill", value: "320", color: S.yellow)
            }

            // Fix 1: new mascot, greeting lives in the bubble
            HStack(alignment: .center, spacing: 14) {
                MascotV2()
                VStack(alignment: .leading, spacing: 2) {
                    Text("Ready, Sayed?")
                        .font(S.font(.title3, .black))
                        .foregroundStyle(S.ink)
                    Text("Day 5 of your streak is waiting 🔥")
                        .font(S.font(.subheadline, .semibold))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 14).padding(.vertical, 12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 18).fill(.white))
                .overlay(alignment: .leading) {
                    Image(systemName: "arrowtriangle.left.fill")
                        .font(.system(size: 14)).foregroundStyle(.white).offset(x: -10)
                }
            }

            // Fix 5: Play is the only big chunky button on the screen
            Chunky(title: "Play", icon: "play.fill", fill: S.orange, shadow: S.orangeDark, text: S.ink)
        }
        .padding(.horizontal, 20)
        .padding(.top, 62)
        .padding(.bottom, 22)
        .background {
            ZStack {
                LinearGradient(colors: [Color(red: 0.20, green: 0.55, blue: 1.0), S.blue],
                               startPoint: .top, endPoint: .bottom)
                GeometryReader { geo in
                    let w = geo.size.width, h = geo.size.height
                    ZStack {
                        Image(systemName: "triangle.fill").font(.system(size: 100)).rotationEffect(.degrees(18))
                            .position(x: w * 0.95, y: h * 0.35)
                        Image(systemName: "circle.fill").font(.system(size: 120))
                            .position(x: w * 0.0, y: h * 0.85)
                    }
                    .foregroundStyle(.white.opacity(0.07))
                }
            }
            .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: 30, bottomTrailingRadius: 30))
        }
    }

    // Fix 4: only Logic is playable, so it gets the big card
    private var continueCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Keep going").font(S.font(.title3, .black)).foregroundStyle(S.ink)
            HStack(spacing: 14) {
                Image(systemName: "puzzlepiece.fill")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 56, height: 56)
                    .background(RoundedRectangle(cornerRadius: 16).fill(.white.opacity(0.22)))
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Logic").font(S.font(.headline)).foregroundStyle(.white)
                        Spacer()
                        Text("Level 3").font(S.font(.caption)).foregroundStyle(.white.opacity(0.9))
                    }
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(.black.opacity(0.18))
                            Capsule().fill(.white).frame(width: geo.size.width * 0.6)
                        }
                    }
                    .frame(height: 8)
                    Text("6 of 10 to Level 4").font(S.font(.caption, .bold)).foregroundStyle(.white.opacity(0.85))
                }
            }
            .padding(16)
            .background(RoundedRectangle(cornerRadius: 20).fill(S.purple))
            .background(RoundedRectangle(cornerRadius: 20)
                .fill(Color(red: 0.38, green: 0.22, blue: 0.75)).offset(y: 4))
            .padding(.bottom, 4)
        }
    }

    private var moreSubjects: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("More subjects").font(S.font(.title3, .black)).foregroundStyle(S.ink)
            HStack(spacing: 10) {
                lockedTile("atom", "Science", S.teal)
                lockedTile("building.columns.fill", "History", S.pink)
                lockedTile("function", "Maths", S.orange)
            }
        }
    }

    private func lockedTile(_ icon: String, _ name: String, _ color: Color) -> some View {
        VStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(color)
                .frame(width: 46, height: 46)
                .background(Circle().fill(color.opacity(0.15)))
            Text(name).font(S.font(.subheadline)).foregroundStyle(S.ink)
            Label("Soon", systemImage: "lock.fill")
                .font(S.font(.caption2, .bold))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(RoundedRectangle(cornerRadius: 18).fill(.white))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(S.line, lineWidth: 1.5))
    }

    private var liveSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Circle().fill(S.wrong).frame(width: 9, height: 9)
                Text("Live now").font(S.font(.title3, .black)).foregroundStyle(S.ink)
            }
            HStack(spacing: 12) {
                HStack(spacing: -10) {
                    ForEach(Array([S.pink, S.teal, S.purple].enumerated()), id: \.offset) { index, color in
                        Circle().fill(color).frame(width: 34, height: 34)
                            .overlay(Text(["H", "A", "M"][index]).font(S.font(.caption)).foregroundStyle(.white))
                            .overlay(Circle().stroke(.white, lineWidth: 3))
                    }
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("Ali's room").font(S.font(.headline)).foregroundStyle(S.ink)
                    Text("Logic · 3/4 players").font(S.font(.caption, .semibold)).foregroundStyle(.secondary)
                }
                Spacer()
                Text("JOIN")
                    .font(S.font(.subheadline))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16).padding(.vertical, 9)
                    .background(Capsule().fill(S.blue))
                    .background(Capsule().fill(S.blueDark).offset(y: 3))
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 18).fill(.white))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(S.line, lineWidth: 1.5))

            HStack(spacing: 10) {
                flatButton("Create room", "plus")
                flatButton("Enter code", "number")
            }
        }
    }

    private func flatButton(_ title: String, _ icon: String) -> some View {
        Label(title, systemImage: icon)
            .font(S.font(.subheadline))
            .foregroundStyle(S.blue)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 13)
            .background(RoundedRectangle(cornerRadius: 14).fill(.white))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(S.line, lineWidth: 1.5))
    }

    private var tabBar: some View {
        HStack {
            tab("house.fill", "Home", on: true)
            tab("gamecontroller.fill", "Play", on: false)
            tab("trophy.fill", "Ranks", on: false)
            tab("person.fill", "Me", on: false)
        }
        .padding(.top, 8)
        .background(Color.white.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) { Rectangle().fill(S.line).frame(height: 1.5) }
    }

    private func tab(_ icon: String, _ title: String, on: Bool) -> some View {
        VStack(spacing: 3) {
            Image(systemName: icon).font(.title3.weight(.bold))
            Text(title).font(S.font(.caption2))
        }
        .foregroundStyle(on ? S.blue : Color(white: 0.65))
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
    }
}

#Preview("Example 1") { Example1() }
#Preview("Example 2") { Example2() }
#Preview("Example 3") { Example3() }
#Preview("Example 4") { Example4() }
#Preview("Example 5") { Example5() }
#Preview("Example 6") { Example6() }
