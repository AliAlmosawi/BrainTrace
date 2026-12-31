//
//  AnimatedMascot.swift
//  BrainTrace
//
//  The app icon's reading brain, alive: its eyes follow the lines in its book, it looks up
//  at you, blinks and breathes. Tap it and it hops. Still when Reduce Motion is on.
//

import SwiftUI

struct AnimatedMascot: View {
    var width: CGFloat = 120

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hop = false

    /// The picture's own size; every position below is measured in it.
    private static let art = CGSize(width: 800, height: 754)

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { context in
            let time = context.date.timeIntervalSinceReferenceDate
            let breath = reduceMotion ? 0 : sin(time * 1.9)
            Image("Mascot")
                .resizable()
                .scaledToFit()
                .overlay {
                    if !reduceMotion { MascotEyes(pose: MascotPose(at: time, lookingUp: hop), art: Self.art) }
                }
                .scaleEffect(x: 1 - 0.006 * breath, y: 1 + 0.012 * breath, anchor: .bottom)
                .rotationEffect(.degrees(reduceMotion ? 0 : 1.4 * sin(time * 0.8)), anchor: .bottom)
        }
        .frame(width: width, height: width * Self.art.height / Self.art.width)
        .scaleEffect(hop ? 1.06 : 1, anchor: .bottom)
        .offset(y: hop ? -width * 0.10 : 0)
        .contentShape(Rectangle())
        .onTapGesture {
            guard !reduceMotion, !hop else { return }
            withAnimation(.spring(duration: 0.28, bounce: 0.5)) { hop = true }
            Task {
                try? await Task.sleep(for: .milliseconds(260))
                withAnimation(.spring(duration: 0.45, bounce: 0.55)) { hop = false }
            }
        }
        .accessibilityHidden(true)      // decoration
    }
}

/// Where the eyes look and how closed they are at one moment. The same 7 seconds repeat.
private struct MascotPose {
    var look = CGSize.zero          // how far the pupils moved, in the picture's points
    var lid: CGFloat = 0            // 0 = open, 1 = closed

    /// (second, x, y): two lines of reading, a look at you, then one more line.
    private static let path: [(at: Double, x: CGFloat, y: CGFloat)] = [
        (0.0, -13, 0), (1.5, 9, 0), (1.7, -13, 4), (3.2, 9, 4), (3.5, 0, -22),
        (5.0, 0, -22), (5.3, -13, 0), (6.8, 9, 0), (7.0, -13, 0)
    ]
    private static let blinks = [3.35, 4.4, 5.2]

    init(at time: Double, lookingUp: Bool) {
        let now = time.truncatingRemainder(dividingBy: 7)
        if lookingUp {
            look = CGSize(width: 0, height: -26)
            return
        }
        if let next = Self.path.firstIndex(where: { $0.at > now }), next > 0 {
            let a = Self.path[next - 1], b = Self.path[next]
            let part = CGFloat((now - a.at) / (b.at - a.at))
            look = CGSize(width: a.x + (b.x - a.x) * part, height: a.y + (b.y - a.y) * part)
        }
        for blink in Self.blinks where abs(now - blink) < 0.11 {
            lid = CGFloat(1 - abs(now - blink) / 0.11)
        }
    }
}

/// Draws the eyes again over the picture, so the pupils and eyelids can move.
private struct MascotEyes: View {
    let pose: MascotPose
    let art: CGSize

    private static let dark = Color(red: 0.06, green: 0.17, blue: 0.10)
    private static let skin = Color(red: 0.20, green: 0.43, blue: 0.40)

    private struct Eye { let center, pupil, dot: CGPoint }
    private static let eyes = [
        Eye(center: CGPoint(x: 325.7, y: 292.3), pupil: CGPoint(x: 334, y: 313.3), dot: CGPoint(x: 296.3, y: 267.3)),
        Eye(center: CGPoint(x: 464.7, y: 293.7), pupil: CGPoint(x: 453.7, y: 313.3), dot: CGPoint(x: 493, y: 266))
    ]

    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / art.width, y: size.height / art.height)
            for eye in Self.eyes {
                var inside = context
                let white = oval(eye.center, 55, 75)
                inside.fill(white, with: .color(.white))
                inside.clip(to: white)
                inside.fill(oval(moved(eye.pupil, 1), 37.5, 50), with: .color(Self.dark))
                inside.fill(oval(moved(eye.dot, 0.5), 9.5, 12.5), with: .color(Self.dark))

                guard pose.lid > 0 else { continue }
                let isShut = pose.lid > 0.75
                let edge = eye.center.y - 78 + 118 * min(pose.lid / 0.75, 1)      // the lid's lower edge
                var lid = context
                lid.clip(to: oval(eye.center, 58.5, 79))
                lid.fill(Path(CGRect(x: eye.center.x - 60, y: eye.center.y - 80, width: 120,
                                     height: isShut ? 160 : edge - eye.center.y + 80)),
                         with: .color(Self.skin))
                // Closed eyes smile. While still closing there's no line: it would look like a frown.
                guard isShut else { continue }
                context.stroke(Path { path in
                    let half: CGFloat = 40
                    path.move(to: CGPoint(x: eye.center.x - half, y: edge - 8))
                    path.addQuadCurve(to: CGPoint(x: eye.center.x + half, y: edge - 8),
                                      control: CGPoint(x: eye.center.x, y: edge + 18))
                }, with: .color(Self.dark), style: StrokeStyle(lineWidth: 6, lineCap: .round))
            }
        }
    }

    private func moved(_ point: CGPoint, _ amount: CGFloat) -> CGPoint {
        CGPoint(x: point.x + pose.look.width * amount, y: point.y + pose.look.height * amount)
    }

    private func oval(_ center: CGPoint, _ x: CGFloat, _ y: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: center.x - x, y: center.y - y, width: x * 2, height: y * 2))
    }
}

/// Lamplight behind the mascot.
struct MascotGlow: View {
    var body: some View {
        GeometryReader { space in
            RadialGradient(colors: [Color.btLamp, Color.btLamp.opacity(0)], center: .center,
                           startRadius: 0, endRadius: min(space.size.width, space.size.height) / 2)
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

extension View {
    /// The mascot peeks over this card (question screens).
    func btMascotOnTop(width: CGFloat = 112) -> some View {
        VStack(spacing: -width * 0.40) {
            AnimatedMascot(width: width)
                .frame(maxWidth: .infinity)
            self.zIndex(1)
        }
    }
}

#Preview {
    AnimatedMascot(width: 300)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(MascotGlow())
        .background(BrainTraceBackground())
}
