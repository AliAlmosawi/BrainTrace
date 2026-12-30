//
//  RadarChartView.swift
//  BrainTrace
//
//  Feature #10 – Achievements & Progress
//  Author: Mujtaba Albeladi (202408648)
//
//  Subject mastery radar chart, drawn with a custom Shape.
//  Each subject is an axis; a value of 100 reaches the outer edge.
//

import SwiftUI

/// A closed polygon with one corner per value.
/// Values are 0.0 – 1.0; the first corner points straight up and the rest go clockwise.
/// `nonisolated` because the project isolates types to the main actor by default,
/// and SwiftUI may draw shapes off the main thread.
nonisolated struct MasteryRadarShape: Shape {
    var values: [Double]

    func path(in rect: CGRect) -> Path {
        var path = Path()
        guard values.count > 2 else { return path }

        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = min(rect.width, rect.height) / 2

        for (index, value) in values.enumerated() {
            let point = MasteryRadarShape.point(index: index, count: values.count,
                                         distance: radius * value, center: center)
            if index == 0 {
                path.move(to: point)
            } else {
                path.addLine(to: point)
            }
        }
        path.closeSubpath()
        return path
    }

    /// Position of a corner: angle starts at -90° (top) and steps clockwise.
    static func point(index: Int, count: Int, distance: CGFloat, center: CGPoint) -> CGPoint {
        let angle = -Double.pi / 2 + 2 * Double.pi * Double(index) / Double(count)
        return CGPoint(x: center.x + distance * CGFloat(cos(angle)),
                       y: center.y + distance * CGFloat(sin(angle)))
    }
}

struct RadarChartView: View {
    let scores: [QuizSubject: Int]

    private let subjects = QuizSubject.allCases   // Logic top, Science right, History bottom, Tech left
    private let gridLevels: [Double] = [0.33, 0.66, 1.0]

    private var values: [Double] {
        subjects.map { Double(scores[$0] ?? 0) / 100.0 }
    }

    /// Highest-scoring subject, highlighted in the labels.
    private var strongestSubject: QuizSubject? {
        subjects.max { (scores[$0] ?? 0) < (scores[$1] ?? 0) }
    }

    var body: some View {
        GeometryReader { geometry in
            let size = min(geometry.size.width, geometry.size.height)
            let radius = size / 2 - 40
            let center = CGPoint(x: geometry.size.width / 2, y: geometry.size.height / 2)

            ZStack {
                // Background grid
                ForEach(gridLevels, id: \.self) { level in
                    MasteryRadarShape(values: Array(repeating: level, count: subjects.count))
                        .stroke(Color.btMuted.opacity(0.25), lineWidth: 1)
                }

                // Axis lines
                Path { path in
                    for index in subjects.indices {
                        path.move(to: CGPoint(x: radius, y: radius))
                        path.addLine(to: MasteryRadarShape.point(index: index, count: subjects.count,
                                                          distance: radius,
                                                          center: CGPoint(x: radius, y: radius)))
                    }
                }
                .stroke(Color.btMuted.opacity(0.25), lineWidth: 1)

                // Player's mastery
                MasteryRadarShape(values: values)
                    .fill(AchievementTheme.teal.opacity(0.18))
                MasteryRadarShape(values: values)
                    .stroke(AchievementTheme.teal, lineWidth: 2)
            }
            .frame(width: radius * 2, height: radius * 2)
            .position(center)

            // Labels outside each corner
            ForEach(Array(subjects.enumerated()), id: \.element) { index, subject in
                let labelPoint = MasteryRadarShape.point(index: index, count: subjects.count,
                                                  distance: radius + 24, center: center)
                let isStrongest = subject == strongestSubject
                Text("\(subject.rawValue) \(scores[subject] ?? 0)")
                    .font(.caption.weight(isStrongest ? .semibold : .regular))
                    .foregroundStyle(isStrongest ? AchievementTheme.accent : .primary)
                    .fixedSize()
                    .position(labelPoint)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: values)
    }
}

#Preview {
    RadarChartView(scores: [.logic: 78, .science: 68, .history: 42, .tech: 80])
        .frame(height: 240)
        .padding()
}
