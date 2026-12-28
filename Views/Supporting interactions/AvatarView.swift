//
//  AvatarView.swift
//  BrainTrace
//
//  Draws an AvatarStyle as flat vector art (Feature 1 · Sayed Ali).
//  Everything is drawn on a 100 × 100 grid and scaled, so the same avatar
//  looks right as a 32 pt list icon or a 120 pt profile picture.
//

import SwiftUI

struct AvatarView: View {
    let style: AvatarStyle
    var size: CGFloat = 64

    var body: some View {
        Canvas { ctx, canvas in
            AvatarDrawing(style: style, unit: canvas.width / 100).draw(in: &ctx)
        }
        .frame(width: size, height: size)
        .background(AvatarPalette.backgrounds[safe: style.background].color)
        .clipShape(Circle())
        .accessibilityHidden(true)
    }
}

/// The signed-in player's avatar, or their initials until they choose one.
struct PlayerAvatar: View {
    var size: CGFloat = 52
    @Environment(PlayerStore.self) private var player

    var body: some View {
        if let avatar = player.settings.avatar {
            AvatarView(style: avatar, size: size)
        } else {
            Text(player.initials)
                .font(.system(size: size * 0.34, weight: .semibold))
                .foregroundStyle(Color.btPrimary)
                .frame(width: size, height: size)
                .background(Color.btCardTint, in: Circle())
        }
    }
}

// MARK: - Drawing

private struct AvatarDrawing {
    let style: AvatarStyle
    let unit: CGFloat

    private var body: AvatarPalette.RGB { AvatarPalette.bodies[safe: style.color] }
    private let ink = AvatarPalette.ink.color

    // MARK: Helpers (all values are on the 100 × 100 grid)

    private func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * unit, y: y * unit) }

    private func circle(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: (x - r) * unit, y: (y - r) * unit, width: 2 * r * unit, height: 2 * r * unit))
    }

    private func rounded(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> Path {
        Path(roundedRect: CGRect(x: x * unit, y: y * unit, width: w * unit, height: h * unit),
             cornerRadius: r * unit, style: .continuous)
    }

    private func stroke(_ ctx: inout GraphicsContext, _ path: Path, _ color: Color, _ width: CGFloat) {
        ctx.stroke(path, with: .color(color),
                   style: StrokeStyle(lineWidth: width * unit, lineCap: .round, lineJoin: .round))
    }

    /// Top of the head, so hats and sprouts sit in the right place on every shape.
    private var top: CGFloat {
        switch style.head {
        case .cloud: 19
        case .round: 22
        case .bean:  21
        }
    }

    // MARK: Head

    /// The head as filled pieces; `grow` makes it bigger for the outline.
    private func headPieces(grow g: CGFloat) -> [Path] {
        switch style.head {
        case .round:
            return [circle(50, 50, 28 + g)]
        case .bean:
            return [rounded(24 - g, 21 - g, 52 + 2 * g, 62 + 2 * g, 26 + g)]
        case .cloud:
            // A centre plus ten bumps: the curly "brain cloud" of the mascot.
            var pieces = [circle(50, 51, 23 + g)]
            for i in 0..<10 {
                let angle = Double(i) / 10 * 2 * .pi - .pi / 2
                pieces.append(circle(50 + 22 * cos(angle), 51 + 21 * sin(angle), 10.5 + g))
            }
            return pieces
        }
    }

    // MARK: Draw

    func draw(in ctx: inout GraphicsContext) {
        // Shoulders
        let shoulders = Path(ellipseIn: CGRect(x: 16 * unit, y: 80 * unit, width: 68 * unit, height: 44 * unit))
        ctx.fill(shoulders, with: .color(body.shaded(0.72)))

        // Head: a darker rim, then the face colour
        for piece in headPieces(grow: 2.2) { ctx.fill(piece, with: .color(body.shaded(0.7))) }
        for piece in headPieces(grow: 0) { ctx.fill(piece, with: .color(body.color)) }

        // Soft highlight, like the mascot's shine
        if style.head == .cloud {
            stroke(&ctx, Path { p in
                p.addArc(center: pt(36, 34), radius: 7 * unit,
                         startAngle: .degrees(200), endAngle: .degrees(260), clockwise: false)
            }, .white.opacity(0.7), 2)
        } else {
            stroke(&ctx, Path { p in
                p.addArc(center: pt(50, 50), radius: 22 * unit,
                         startAngle: .degrees(205), endAngle: .degrees(240), clockwise: false)
            }, .white.opacity(0.55), 2.4)
        }

        // Cheeks
        let blush = Color(red: 0.95, green: 0.55, blue: 0.55).opacity(0.35)
        ctx.fill(circle(33, 60, 4.5), with: .color(blush))
        ctx.fill(circle(67, 60, 4.5), with: .color(blush))

        drawEyes(&ctx)

        // Smile
        stroke(&ctx, Path { p in
            p.move(to: pt(45, 63))
            p.addQuadCurve(to: pt(55, 63), control: pt(50, 68))
        }, ink, 2.2)

        drawExtra(&ctx)
    }

    private func drawEyes(_ ctx: inout GraphicsContext) {
        for x in [41.0, 59.0] as [CGFloat] {
            switch style.eyes {
            case .wide:
                ctx.fill(circle(x, 50, 7.5), with: .color(.white))
                stroke(&ctx, circle(x, 50, 7.5), ink, 1.2)
                ctx.fill(circle(x + 0.5, 48.5, 4.3), with: .color(ink))
                ctx.fill(circle(x + 1.8, 47, 1.3), with: .color(.white))
            case .happy:
                stroke(&ctx, Path { p in
                    p.move(to: pt(x - 5, 52))
                    p.addQuadCurve(to: pt(x + 5, 52), control: pt(x, 44))
                }, ink, 2.6)
            case .sleepy:
                stroke(&ctx, Path { p in
                    p.move(to: pt(x - 5, 49))
                    p.addQuadCurve(to: pt(x + 5, 49), control: pt(x, 55))
                }, ink, 2.6)
            case .dots:
                ctx.fill(circle(x, 50, 3.4), with: .color(ink))
            }
        }
    }

    private func drawExtra(_ ctx: inout GraphicsContext) {
        let t = top
        let mustard = AvatarPalette.bodies[2]
        // Hats and headphones use terracotta, or mustard when the face is already terracotta/rose.
        let coral = [3, 6].contains(style.color) ? AvatarPalette.bodies[2] : AvatarPalette.bodies[3]
        let rose = Color(red: 0.86, green: 0.36, blue: 0.42)
        let leaf = Color(red: 0.36, green: 0.68, blue: 0.42)

        switch style.extra {
        case .none:
            break

        case .glasses:
            stroke(&ctx, circle(41, 50, 10), ink, 2)
            stroke(&ctx, circle(59, 50, 10), ink, 2)
            stroke(&ctx, Path { p in
                p.move(to: pt(31, 48)); p.addLine(to: pt(25, 46))
                p.move(to: pt(69, 48)); p.addLine(to: pt(75, 46))
            }, ink, 2)

        case .gradCap:
            let cap = rounded(35, t + 1, 30, 12, 3)
            ctx.fill(cap, with: .color(ink.opacity(0.92)))
            let board = Path { p in
                p.move(to: pt(50, t - 9))
                p.addLine(to: pt(84, t + 1))
                p.addLine(to: pt(50, t + 11))
                p.addLine(to: pt(16, t + 1))
                p.closeSubpath()
            }
            ctx.fill(board, with: .color(ink))
            stroke(&ctx, Path { p in
                p.move(to: pt(50, t + 1))
                p.addLine(to: pt(76, t + 5))
                p.addLine(to: pt(76, t + 17))
            }, mustard.color, 1.8)
            ctx.fill(circle(76, t + 18, 2.6), with: .color(mustard.color))

        case .headphones:
            stroke(&ctx, Path { p in
                p.addArc(center: pt(50, 52), radius: 33 * unit,
                         startAngle: .degrees(192), endAngle: .degrees(348), clockwise: false)
            }, ink, 4.2)
            for x in [11.0, 77.0] as [CGFloat] {
                ctx.fill(rounded(x, 42, 12, 21, 5), with: .color(coral.color))
                stroke(&ctx, rounded(x, 42, 12, 21, 5), coral.shaded(0.7), 1.2)
            }

        case .beanie:
            let dome = Path { p in
                p.move(to: pt(19, t + 16))
                p.addQuadCurve(to: pt(81, t + 16), control: pt(50, t - 24))
                p.closeSubpath()
            }
            ctx.fill(dome, with: .color(coral.color))
            ctx.fill(rounded(17, t + 9, 66, 11, 5.5), with: .color(coral.shaded(0.8)))
            ctx.fill(circle(50, t - 6, 6), with: .color(AvatarPalette.backgrounds[0].color))
            stroke(&ctx, circle(50, t - 6, 6), coral.shaded(0.7), 1)

        case .bow:
            let cx: CGFloat = 67, cy = t + 7
            let bow = Path { p in
                p.move(to: pt(cx, cy)); p.addLine(to: pt(cx - 11, cy - 7)); p.addLine(to: pt(cx - 11, cy + 7)); p.closeSubpath()
                p.move(to: pt(cx, cy)); p.addLine(to: pt(cx + 11, cy - 7)); p.addLine(to: pt(cx + 11, cy + 7)); p.closeSubpath()
            }
            ctx.fill(bow, with: .color(rose))
            stroke(&ctx, bow, rose.opacity(0.6), 1.6)
            ctx.fill(circle(cx, cy, 3.4), with: .color(Color(red: 0.70, green: 0.25, blue: 0.32)))

        case .sprout:
            stroke(&ctx, Path { p in
                p.move(to: pt(50, t + 3))
                p.addQuadCurve(to: pt(51, t - 11), control: pt(47, t - 4))
            }, leaf, 2.4)
            let leaves = Path { p in
                p.move(to: pt(51, t - 10))
                p.addQuadCurve(to: pt(63, t - 17), control: pt(61, t - 8))
                p.addQuadCurve(to: pt(51, t - 10), control: pt(54, t - 19))
                p.move(to: pt(50, t - 7))
                p.addQuadCurve(to: pt(39, t - 13), control: pt(41, t - 5))
                p.addQuadCurve(to: pt(50, t - 7), control: pt(47, t - 15))
            }
            ctx.fill(leaves, with: .color(leaf))
        }
    }
}

extension Array {
    /// Out-of-range indexes fall back to the first element (old saves never crash).
    subscript(safe index: Int) -> Element {
        indices.contains(index) ? self[index] : self[0]
    }
}

#Preview {
    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 16) {
        ForEach(AvatarStyle.presets, id: \.self) { AvatarView(style: $0, size: 80) }
    }
    .padding()
}
