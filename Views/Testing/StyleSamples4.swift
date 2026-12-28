//
//  StyleSamples4.swift
//  BrainTrace
//
//  TEMPORARY: more designs in the layout of Example 25b (the user's favourite):
//  a coloured header with a shaped bottom edge, a white Quick play card that
//  overlaps it, round-icon room buttons, pills and a tab indicator.
//  One template (HeroSample), many themes, so they're easy to compare.
//  Only the real Home content is shown. Previews only, Debug builds only.
//
//  31 Sunset coral    35 Mint fresh      39 Ember
//  32 Forest hills    36 Citrus pop      40 Royal gold
//  33 Lavender cloud  37 Berry splash    41 Deep ocean (dark)
//  34 Night peaks     38 Sky day         42 Sand & sea
//

#if DEBUG
import SwiftUI

// MARK: - Theme

/// Shape of the bottom edge of the coloured header.
enum HeroEdgeStyle { case wave, curve, hills, zigzag, scallop, mountains, slant }

struct HeroTheme {
    var name: String
    var hero: [Color]                 // header gradient, top-leading → bottom-trailing
    var heroInk: Color = .white       // text on the header
    var button: [Color]               // Play button gradient
    var buttonInk: Color = .white     // Play button text
    var accent: Color                 // icons, links, Open pill
    var warm: Color                   // trophy + streak flame
    var ink: Color                    // text on the body
    var body: Color                   // page background under the header
    var card: Color = .white
    var chip: Color
    var edge: HeroEdgeStyle
    var decoration: String            // SF Symbol scattered on the header
    var cardIcon: String              // small symbol in the Quick play card corner
    var design: Font.Design = .rounded

    func font(_ style: Font.TextStyle, _ weight: Font.Weight = .bold) -> Font {
        .system(style, design: design).weight(weight)
    }
}

/// The page-coloured area under the header; its top follows the chosen edge.
struct HeroEdge: Shape {
    var style: HeroEdgeStyle

    func path(in r: CGRect) -> Path {
        let w = r.width, h = r.height
        var p = Path()
        p.move(to: CGPoint(x: 0, y: h))
        switch style {
        case .wave:
            p.addLine(to: CGPoint(x: 0, y: h * 0.5))
            for x in stride(from: 0, through: w, by: 4) {
                p.addLine(to: CGPoint(x: x, y: h * 0.5 + sin(x / w * .pi * 3) * h * 0.28))
            }
        case .curve:
            p.addLine(to: CGPoint(x: 0, y: h * 0.15))
            p.addQuadCurve(to: CGPoint(x: w, y: h * 0.15), control: CGPoint(x: w / 2, y: h * 1.25))
        case .hills:
            p.addLine(to: CGPoint(x: 0, y: h * 0.55))
            p.addQuadCurve(to: CGPoint(x: w * 0.55, y: h * 0.5), control: CGPoint(x: w * 0.25, y: -h * 0.15))
            p.addQuadCurve(to: CGPoint(x: w, y: h * 0.4), control: CGPoint(x: w * 0.8, y: h * 0.05))
        case .zigzag:
            p.addLine(to: CGPoint(x: 0, y: h * 0.75))
            var x: CGFloat = 0
            var up = true
            while x < w {
                x += 22
                p.addLine(to: CGPoint(x: min(x, w), y: up ? h * 0.3 : h * 0.75))
                up.toggle()
            }
        case .scallop:
            let count = 7
            let segment = w / CGFloat(count)
            p.addLine(to: CGPoint(x: 0, y: h * 0.7))
            for i in 0..<count {
                let x = CGFloat(i) * segment
                p.addQuadCurve(to: CGPoint(x: x + segment, y: h * 0.7),
                               control: CGPoint(x: x + segment / 2, y: -h * 0.1))
            }
        case .mountains:
            let peaks: [(CGFloat, CGFloat)] = [(0, 0.8), (0.18, 0.25), (0.32, 0.6), (0.5, 0.05),
                                               (0.66, 0.55), (0.82, 0.2), (1, 0.7)]
            for (i, peak) in peaks.enumerated() {
                let point = CGPoint(x: w * peak.0, y: h * peak.1)
                if i == 0 { p.addLine(to: point) } else { p.addLine(to: point) }
            }
        case .slant:
            p.addLine(to: CGPoint(x: 0, y: h * 0.95))
            p.addLine(to: CGPoint(x: w, y: h * 0.1))
        }
        p.addLine(to: CGPoint(x: w, y: h))
        p.closeSubpath()
        return p
    }
}

// MARK: - Template (same structure as Example 25b)

struct HeroSample: View {
    let t: HeroTheme

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 0) {
                    hero
                    VStack(alignment: .leading, spacing: 20) {
                        quickPlay.padding(.top, -44)
                        SampleSectionHeader(title: Real.circle, color: t.ink, accent: t.accent, font: t.font(.headline))
                        HStack(spacing: 12) {
                            roomButton("Create room", "plus")
                            roomButton("Join room", "number")
                        }
                        SampleSectionHeader(title: "Up next", trailing: "Tournaments →", color: t.ink,
                                            accent: t.accent, font: t.font(.headline))
                        tournamentRow
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 24)
                }
            }
            .ignoresSafeArea(edges: .top)
            IndicatorTabBar(active: t.accent, inactive: t.ink.opacity(0.35), background: t.card,
                            line: t.accent.opacity(0.15), design: t.design)
        }
        .background(t.body.ignoresSafeArea())
    }

    // MARK: Header

    private var hero: some View {
        VStack(alignment: .leading, spacing: 16) {
            SampleTag(text: t.name, color: t.heroInk)
            HStack(spacing: 10) {
                Text("SA").font(t.font(.subheadline)).foregroundStyle(t.hero.last ?? t.accent)
                    .frame(width: 44, height: 44).background(Circle().fill(.white))
                VStack(alignment: .leading, spacing: 1) {
                    Text(Real.handle).font(t.font(.subheadline))
                    Text(Real.level).font(t.font(.caption, .regular)).opacity(0.8)
                }
                Spacer()
                Label(Real.streak, systemImage: "flame.fill")
                    .font(t.font(.caption))
                    .padding(.horizontal, 10).padding(.vertical, 7)
                    .background(Capsule().fill(t.heroInk.opacity(0.18)))
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(Real.greeting).font(t.font(.largeTitle))
                Text(Real.tagline).font(t.font(.subheadline, .regular)).opacity(0.85)
            }
        }
        .foregroundStyle(t.heroInk)
        .padding(.horizontal, 20)
        .padding(.top, 62)
        .padding(.bottom, 110)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            ZStack {
                LinearGradient(colors: t.hero, startPoint: .topLeading, endPoint: .bottomTrailing)
                decorations
            }
        }
        .overlay(alignment: .bottom) {
            ZStack(alignment: .bottom) {
                HeroEdge(style: t.edge).fill(t.body.opacity(0.3)).frame(height: 76).offset(y: -8)
                HeroEdge(style: t.edge).fill(t.body).frame(height: 64)
            }
        }
    }

    /// The theme's symbol scattered on the right side of the header.
    private var decorations: some View {
        let spots: [(x: CGFloat, y: CGFloat, size: CGFloat, opacity: Double)] = [
            (150, 50, 70, 0.16), (95, 85, 26, 0.18), (-150, 90, 16, 0.14), (165, -70, 22, 0.12), (40, -95, 14, 0.12)
        ]
        return ZStack {
            ForEach(spots.indices, id: \.self) { i in
                Image(systemName: t.decoration)
                    .font(.system(size: spots[i].size, weight: .semibold))
                    .foregroundStyle(t.heroInk.opacity(spots[i].opacity))
                    .offset(x: spots[i].x, y: spots[i].y)
            }
        }
    }

    // MARK: Body

    private var quickPlay: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(Real.quickTitle).font(t.font(.title3, .heavy)).foregroundStyle(t.ink)
                Spacer()
                Image(systemName: t.cardIcon).foregroundStyle(t.accent.opacity(0.4)).font(.title2)
            }
            Text(Real.quickLine).font(t.font(.headline, .semibold)).foregroundStyle(t.ink)
            QuickInfoChips(text: t.ink, fill: t.chip, font: t.design)
            Label("Play", systemImage: "play.fill")
                .font(t.font(.headline))
                .foregroundStyle(t.buttonInk)
                .frame(maxWidth: .infinity).padding(.vertical, 15)
                .background(Capsule().fill(LinearGradient(colors: t.button, startPoint: .leading, endPoint: .trailing)))
                .shadow(color: (t.button.first ?? t.accent).opacity(0.4), radius: 10, y: 6)
                .padding(.top, 4)
        }
        .padding(20)
        .background(RoundedRectangle(cornerRadius: 26).fill(t.card)
            .shadow(color: .black.opacity(0.12), radius: 18, y: 10))
    }

    private func roomButton(_ title: String, _ icon: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon).font(.subheadline.weight(.bold)).foregroundStyle(.white)
                .frame(width: 32, height: 32).background(Circle().fill(t.accent))
            Text(title).font(t.font(.subheadline)).foregroundStyle(t.ink)
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 18).fill(t.card)
            .shadow(color: .black.opacity(0.06), radius: 8, y: 4))
    }

    private var tournamentRow: some View {
        HStack(spacing: 12) {
            Image(systemName: "trophy.fill").foregroundStyle(t.warm)
                .frame(width: 42, height: 42).background(Circle().fill(t.warm.opacity(0.15)))
            VStack(alignment: .leading, spacing: 2) {
                Text(Real.tournament).font(t.font(.subheadline)).foregroundStyle(t.ink)
                Text(Real.tournamentInfo).font(t.font(.caption, .regular)).foregroundStyle(t.ink.opacity(0.6))
            }
            Spacer()
            Text("Open").font(t.font(.caption)).foregroundStyle(.white)
                .padding(.horizontal, 10).padding(.vertical, 5)
                .background(Capsule().fill(t.accent))
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 20).fill(t.card)
            .shadow(color: .black.opacity(0.06), radius: 10, y: 4))
    }
}

// MARK: - Themes

enum HeroThemes {
    static let sunset = HeroTheme(
        name: "Example 31 · Sunset coral",
        hero: [rgb(1.00, 0.62, 0.35), rgb(0.95, 0.33, 0.45)],
        button: [rgb(1.00, 0.55, 0.35), rgb(0.93, 0.30, 0.45)],
        accent: rgb(0.93, 0.35, 0.42), warm: rgb(1.00, 0.60, 0.20), ink: rgb(0.35, 0.14, 0.18),
        body: rgb(1.00, 0.97, 0.95), chip: rgb(0.95, 0.35, 0.42).opacity(0.1),
        edge: .curve, decoration: "sun.max.fill", cardIcon: "sun.horizon.fill")

    static let forest = HeroTheme(
        name: "Example 32 · Forest hills",
        hero: [rgb(0.30, 0.70, 0.45), rgb(0.08, 0.40, 0.35)],
        button: [rgb(0.30, 0.70, 0.45), rgb(0.08, 0.42, 0.36)],
        accent: rgb(0.15, 0.55, 0.40), warm: rgb(0.95, 0.65, 0.25), ink: rgb(0.08, 0.28, 0.22),
        body: rgb(0.95, 0.98, 0.95), chip: rgb(0.15, 0.55, 0.40).opacity(0.1),
        edge: .hills, decoration: "leaf.fill", cardIcon: "tree.fill")

    static let lavender = HeroTheme(
        name: "Example 33 · Lavender cloud",
        hero: [rgb(0.70, 0.55, 1.00), rgb(0.42, 0.30, 0.85)],
        button: [rgb(0.68, 0.52, 1.00), rgb(0.42, 0.30, 0.85)],
        accent: rgb(0.50, 0.38, 0.92), warm: rgb(1.00, 0.55, 0.65), ink: rgb(0.22, 0.16, 0.42),
        body: rgb(0.97, 0.96, 1.00), chip: rgb(0.50, 0.38, 0.92).opacity(0.1),
        edge: .scallop, decoration: "sparkle", cardIcon: "cloud.fill")

    static let night = HeroTheme(
        name: "Example 34 · Night peaks",
        hero: [rgb(0.18, 0.20, 0.50), rgb(0.06, 0.07, 0.22)],
        button: [rgb(0.35, 0.40, 0.95), rgb(0.20, 0.22, 0.70)],
        accent: rgb(0.30, 0.35, 0.88), warm: rgb(1.00, 0.75, 0.30), ink: rgb(0.10, 0.12, 0.30),
        body: rgb(0.95, 0.96, 1.00), chip: rgb(0.30, 0.35, 0.88).opacity(0.1),
        edge: .mountains, decoration: "star.fill", cardIcon: "moon.stars.fill")

    static let mint = HeroTheme(
        name: "Example 35 · Mint fresh",
        hero: [rgb(0.45, 0.92, 0.78), rgb(0.05, 0.62, 0.62)],
        button: [rgb(0.20, 0.82, 0.70), rgb(0.05, 0.58, 0.60)],
        accent: rgb(0.05, 0.62, 0.58), warm: rgb(1.00, 0.55, 0.45), ink: rgb(0.05, 0.28, 0.30),
        body: rgb(0.95, 1.00, 0.98), chip: rgb(0.05, 0.62, 0.58).opacity(0.1),
        edge: .wave, decoration: "circle.fill", cardIcon: "drop.fill")

    static let citrus = HeroTheme(
        name: "Example 36 · Citrus pop",
        hero: [rgb(1.00, 0.86, 0.30), rgb(1.00, 0.58, 0.15)],
        heroInk: rgb(0.35, 0.18, 0.02),
        button: [rgb(1.00, 0.70, 0.15), rgb(0.95, 0.45, 0.10)],
        accent: rgb(0.95, 0.50, 0.08), warm: rgb(0.90, 0.30, 0.30), ink: rgb(0.32, 0.18, 0.04),
        body: rgb(1.00, 0.98, 0.92), chip: rgb(0.95, 0.50, 0.08).opacity(0.12),
        edge: .zigzag, decoration: "circle.hexagongrid.fill", cardIcon: "bolt.fill")

    static let berry = HeroTheme(
        name: "Example 37 · Berry splash",
        hero: [rgb(0.95, 0.30, 0.60), rgb(0.50, 0.15, 0.60)],
        button: [rgb(0.95, 0.30, 0.60), rgb(0.55, 0.18, 0.65)],
        accent: rgb(0.82, 0.22, 0.58), warm: rgb(1.00, 0.62, 0.25), ink: rgb(0.30, 0.08, 0.28),
        body: rgb(1.00, 0.96, 0.98), chip: rgb(0.82, 0.22, 0.58).opacity(0.1),
        edge: .wave, decoration: "heart.fill", cardIcon: "sparkles")

    static let sky = HeroTheme(
        name: "Example 38 · Sky day",
        hero: [rgb(0.55, 0.80, 1.00), rgb(0.20, 0.50, 0.95)],
        button: [rgb(0.35, 0.68, 1.00), rgb(0.18, 0.45, 0.92)],
        accent: rgb(0.20, 0.50, 0.95), warm: rgb(1.00, 0.70, 0.20), ink: rgb(0.08, 0.20, 0.42),
        body: rgb(0.96, 0.98, 1.00), chip: rgb(0.20, 0.50, 0.95).opacity(0.1),
        edge: .scallop, decoration: "cloud.fill", cardIcon: "paperplane.fill")

    static let ember = HeroTheme(
        name: "Example 39 · Ember",
        hero: [rgb(1.00, 0.45, 0.20), rgb(0.80, 0.12, 0.18)],
        button: [rgb(1.00, 0.45, 0.20), rgb(0.82, 0.15, 0.20)],
        accent: rgb(0.88, 0.25, 0.18), warm: rgb(1.00, 0.70, 0.15), ink: rgb(0.32, 0.10, 0.08),
        body: rgb(1.00, 0.97, 0.95), chip: rgb(0.88, 0.25, 0.18).opacity(0.1),
        edge: .slant, decoration: "flame.fill", cardIcon: "flame.fill")

    static let royal = HeroTheme(
        name: "Example 40 · Royal gold",
        hero: [rgb(0.28, 0.22, 0.70), rgb(0.10, 0.08, 0.35)],
        button: [rgb(0.95, 0.78, 0.40), rgb(0.80, 0.58, 0.22)], buttonInk: rgb(0.14, 0.11, 0.35),
        accent: rgb(0.32, 0.25, 0.75), warm: rgb(0.85, 0.65, 0.25), ink: rgb(0.14, 0.11, 0.35),
        body: rgb(0.97, 0.96, 1.00), chip: rgb(0.85, 0.65, 0.25).opacity(0.15),
        edge: .curve, decoration: "diamond.fill", cardIcon: "crown.fill", design: .serif)

    static let deepOcean = HeroTheme(
        name: "Example 41 · Deep ocean (dark)",
        hero: [rgb(0.08, 0.55, 0.70), rgb(0.03, 0.18, 0.35)],
        button: [rgb(0.15, 0.80, 0.85), rgb(0.05, 0.50, 0.70)],
        accent: rgb(0.20, 0.80, 0.85), warm: rgb(1.00, 0.55, 0.45), ink: .white,
        body: rgb(0.04, 0.10, 0.18), card: rgb(0.08, 0.17, 0.27), chip: rgb(0.20, 0.80, 0.85).opacity(0.15),
        edge: .wave, decoration: "circle", cardIcon: "drop.fill")

    static let sandSea = HeroTheme(
        name: "Example 42 · Sand & sea",
        hero: [rgb(0.10, 0.70, 0.75), rgb(0.05, 0.40, 0.55)],
        button: [rgb(0.10, 0.70, 0.75), rgb(0.05, 0.42, 0.58)],
        accent: rgb(0.05, 0.55, 0.62), warm: rgb(0.95, 0.55, 0.30), ink: rgb(0.30, 0.22, 0.14),
        body: rgb(0.98, 0.94, 0.86), card: rgb(1.00, 0.99, 0.96), chip: rgb(0.95, 0.55, 0.30).opacity(0.12),
        edge: .wave, decoration: "sun.max.fill", cardIcon: "beach.umbrella.fill")
}

// MARK: - Previews

#Preview("31 · Sunset coral") { HeroSample(t: HeroThemes.sunset) }
#Preview("32 · Forest hills") { HeroSample(t: HeroThemes.forest) }
#Preview("33 · Lavender cloud") { HeroSample(t: HeroThemes.lavender) }
#Preview("34 · Night peaks") { HeroSample(t: HeroThemes.night) }
#Preview("35 · Mint fresh") { HeroSample(t: HeroThemes.mint) }
#Preview("36 · Citrus pop") { HeroSample(t: HeroThemes.citrus) }
#Preview("37 · Berry splash") { HeroSample(t: HeroThemes.berry) }
#Preview("38 · Sky day") { HeroSample(t: HeroThemes.sky) }
#Preview("39 · Ember") { HeroSample(t: HeroThemes.ember) }
#Preview("40 · Royal gold") { HeroSample(t: HeroThemes.royal) }
#Preview("41 · Deep ocean (dark)") { HeroSample(t: HeroThemes.deepOcean) }
#Preview("42 · Sand & sea") { HeroSample(t: HeroThemes.sandSea) }
#endif
