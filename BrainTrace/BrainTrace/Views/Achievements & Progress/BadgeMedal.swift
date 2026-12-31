//
//  BadgeMedal.swift
//  BrainTrace
//
//  Feature #10 – Achievements & Progress
//  How a badge looks. The rarer it is, the richer the medal:
//    common    a round aqua medal
//    rare      a blue hexagon
//    epic      a purple star with a glow
//    legendary a gold sunburst with laurels
//  Tournament badges are gold, silver and bronze with a ribbon and the place on them.
//

import SwiftUI

// MARK: - Colours

private struct MedalPalette {
    let light: Color, mid: Color, dark: Color

    static func of(_ rarity: BadgeRarity, place: Int?) -> MedalPalette {
        switch place {
        case 1: return gold
        case 2: return MedalPalette(light: Color(hex: 0xF7FAFD), mid: Color(hex: 0xA9B7C6), dark: Color(hex: 0x566576))
        case 3: return MedalPalette(light: Color(hex: 0xFFD9B5), mid: Color(hex: 0xCD7F42), dark: Color(hex: 0x74390F))
        default: break
        }
        switch rarity {
        case .common: return MedalPalette(light: Color(hex: 0xC9F1F5), mid: Color(hex: 0x3C9DB3), dark: Color(hex: 0x14566A))
        case .rare: return MedalPalette(light: Color(hex: 0xC4DCFF), mid: Color(hex: 0x3B7DE0), dark: Color(hex: 0x173F8A))
        case .epic: return MedalPalette(light: Color(hex: 0xEBCFFF), mid: Color(hex: 0x9250D8), dark: Color(hex: 0x4A1E86))
        case .legendary: return gold
        }
    }

    private static let gold = MedalPalette(light: Color(hex: 0xFFF3B8), mid: Color(hex: 0xF2B01E), dark: Color(hex: 0x8A5200))
}

extension BadgeRarity {
    /// The outline: a circle, or a star with this many points.
    fileprivate var shape: MedalShape {
        switch self {
        case .common: MedalShape(points: 0, depth: 1)
        case .rare: MedalShape(points: 6, depth: 0.93)
        case .epic: MedalShape(points: 8, depth: 0.84)
        case .legendary: MedalShape(points: 16, depth: 0.88)
        }
    }
}

/// A circle (0 points) or a star whose inner corners sit at `depth` of the radius.
private struct MedalShape: InsettableShape {
    let points: Int
    let depth: CGFloat
    var inset: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        let radius = min(rect.width, rect.height) / 2 - inset
        let center = CGPoint(x: rect.midX, y: rect.midY)
        guard points > 0 else {
            return Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
        }
        var path = Path()
        for i in 0..<(points * 2) {
            let angle = Double(i) * .pi / Double(points) - .pi / 2
            let r = i.isMultiple(of: 2) ? radius : radius * depth
            let point = CGPoint(x: center.x + cos(angle) * r, y: center.y + sin(angle) * r)
            if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.closeSubpath()
        return path
    }

    func inset(by amount: CGFloat) -> MedalShape {
        var copy = self
        copy.inset += amount
        return copy
    }
}

// MARK: - Medal

struct BadgeMedal: View {
    let badge: Achievement
    var size: CGFloat = 56
    /// A band of light runs over the medal (only when it's just been won).
    var shines = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shineAcross = false

    private var isLocked: Bool { !badge.isUnlocked }

    var body: some View {
        let colors = MedalPalette.of(badge.rarity, place: badge.place)
        let shape = badge.rarity.shape

        ZStack {
            if badge.place != nil { ribbon(colors) }
            if badge.rarity == .legendary && !isLocked { laurels(colors) }

            ZStack {
                shape.fill(LinearGradient(colors: [colors.light, colors.mid, colors.dark],
                                          startPoint: .topLeading, endPoint: .bottomTrailing))
                Circle()
                    .fill(RadialGradient(colors: [colors.mid, colors.dark], center: .init(x: 0.35, y: 0.25),
                                         startRadius: 0, endRadius: size * 0.5))
                    .padding(size * 0.13)
                Circle()
                    .strokeBorder(colors.light.opacity(0.85), lineWidth: max(1, size * 0.02))
                    .padding(size * 0.13)
                Image(systemName: isLocked ? "lock.fill" : badge.iconName)
                    .font(.system(size: size * 0.32, weight: .bold))
                    .foregroundStyle(.white)
                    .shadow(color: colors.dark.opacity(0.6), radius: size * 0.02, y: size * 0.015)
            }
            .overlay { if shines && !reduceMotion { shine.clipShape(shape) } }
            .frame(width: size * 0.84, height: size * 0.84)
            .shadow(color: colors.dark.opacity(isLocked ? 0 : 0.35), radius: size * 0.05, y: size * 0.03)
            .overlay(alignment: .bottom) { if let place = badge.place { number(place, colors) } }
        }
        .frame(width: size, height: size)
        .grayscale(isLocked ? 1 : 0)
        .opacity(isLocked ? 0.45 : 1)
        .accessibilityHidden(true)
    }

    private func ribbon(_ colors: MedalPalette) -> some View {
        HStack(spacing: size * 0.06) {
            RoundedRectangle(cornerRadius: size * 0.03).rotationEffect(.degrees(16))
            RoundedRectangle(cornerRadius: size * 0.03).rotationEffect(.degrees(-16))
        }
        .foregroundStyle(LinearGradient(colors: [Color(hex: 0x1A7A94), Color(hex: 0x0F4F63)], startPoint: .top, endPoint: .bottom))
        .frame(width: size * 0.5, height: size * 0.42)
        .offset(y: size * 0.34)
    }

    private func laurels(_ colors: MedalPalette) -> some View {
        HStack(spacing: size * 0.62) {
            Image(systemName: "laurel.leading")
            Image(systemName: "laurel.trailing")
        }
        .font(.system(size: size * 0.46, weight: .semibold))
        .foregroundStyle(colors.mid)
        .fixedSize()
    }

    private func number(_ place: Int, _ colors: MedalPalette) -> some View {
        Text("\(place)")
            .font(.system(size: size * 0.17, weight: .heavy, design: .rounded))
            .foregroundStyle(colors.dark)
            .frame(width: size * 0.26, height: size * 0.26)
            .background(Circle().fill(colors.light))
            .overlay(Circle().strokeBorder(colors.dark.opacity(0.5), lineWidth: max(1, size * 0.012)))
            .offset(y: size * 0.07)
    }

    private var shine: some View {
        LinearGradient(colors: [.clear, .white.opacity(0.65), .clear], startPoint: .leading, endPoint: .trailing)
            .frame(width: size * 0.3, height: size * 1.4)
            .rotationEffect(.degrees(22))
            .offset(x: shineAcross ? size : -size)
            .onAppear {
                withAnimation(.easeInOut(duration: 1.3).delay(0.7).repeatForever(autoreverses: false).speed(0.7)) {
                    shineAcross = true
                }
            }
    }
}

/// "LEGENDARY" in the badge's own colour.
struct RarityPill: View {
    let badge: Achievement

    var body: some View {
        let colors = MedalPalette.of(badge.rarity, place: badge.place)
        Text(badge.rarity.title.uppercased())
            .font(.caption2.weight(.heavy))
            .tracking(1)
            .foregroundStyle(colors.dark)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(Capsule().fill(colors.light))
            .overlay(Capsule().strokeBorder(colors.mid, lineWidth: 1))
    }
}

// MARK: - Just won

/// The big medal in "New badge unlocked". It spins in; epic and legendary ones have light behind them.
struct BadgeReveal: View {
    let badge: Achievement

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isIn = false
    @State private var turn = false

    private var hasRays: Bool { badge.rarity >= .epic }

    var body: some View {
        let colors = MedalPalette.of(badge.rarity, place: badge.place)
        ZStack {
            Circle()
                .fill(RadialGradient(colors: [colors.mid.opacity(hasRays ? 0.5 : 0.28), .clear],
                                     center: .center, startRadius: 20, endRadius: 115))
                .frame(width: 230, height: 230)
            if hasRays {
                Rays(count: badge.rarity == .legendary ? 16 : 10)
                    .fill(RadialGradient(colors: [colors.mid.opacity(0.55), colors.mid.opacity(0)],
                                         center: .center, startRadius: 40, endRadius: 115))
                    .frame(width: 230, height: 230)
                    .rotationEffect(.degrees(turn ? 360 : 0))
            }
            BadgeMedal(badge: badge, size: 140, shines: true)
                .scaleEffect(isIn ? 1 : 0.2)
                .rotation3DEffect(.degrees(isIn ? 0 : 540), axis: (x: 0, y: 1, z: 0))
        }
        .frame(height: 200)
        .opacity(isIn ? 1 : 0)
        .onAppear {
            if reduceMotion { isIn = true; return }
            withAnimation(.spring(response: 0.9, dampingFraction: 0.65)) { isIn = true }
            withAnimation(.linear(duration: 24).repeatForever(autoreverses: false)) { turn = true }
        }
    }
}

private struct Rays: Shape {
    let count: Int

    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY), radius = min(rect.width, rect.height) / 2
        var path = Path()
        for i in 0..<count {
            let start = Double(i) / Double(count) * 2 * .pi, width = .pi / Double(count)
            path.move(to: center)
            path.addLine(to: CGPoint(x: center.x + cos(start) * radius, y: center.y + sin(start) * radius))
            path.addLine(to: CGPoint(x: center.x + cos(start + width) * radius, y: center.y + sin(start + width) * radius))
            path.closeSubpath()
        }
        return path
    }
}

#if DEBUG
extension Achievement {
    /// Previews: every kind of medal.
    static let samples: [Achievement] = [
        .tournament(id: "a", place: 1, name: "Logic Clash"),
        .tournament(id: "b", place: 2, name: "Football Duels"),
        .tournament(id: "c", place: 3, name: "Science Cup"),
        Achievement(id: "marathon-mind", title: "Marathon Mind", detail: "Play 50 matches", iconName: "figure.run", target: 50, progress: 50),
        Achievement(id: "history-buff", title: "History Buff", detail: "Reach 60 mastery in History", iconName: "books.vertical", target: 60, progress: 60),
        Achievement(id: "seven-day-explorer", title: "7-day Explorer", detail: "A full week of showing up", iconName: "flame", target: 7, progress: 7),
        Achievement(id: "first-victory", title: "First Victory", detail: "Win your first match", iconName: "trophy", target: 1, progress: 1),
        Achievement(id: "sharp-shooter", title: "Sharp Shooter", detail: "Every answer right in one match", iconName: "scope", target: 1, progress: 0)
    ]
}
#endif

#Preview("All medals") {
    LazyVGrid(columns: [GridItem(), GridItem(), GridItem()], spacing: 18) {
        ForEach(Achievement.samples) { badge in
            VStack(spacing: 6) {
                BadgeMedal(badge: badge, size: 96)
                Text(badge.title).font(.caption.bold()).foregroundStyle(Color.btInk)
                RarityPill(badge: badge)
            }
        }
    }
    .padding(16)
    .frame(maxHeight: .infinity)
    .background(BrainTraceBackground())
}
