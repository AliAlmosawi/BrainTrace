//
//  RadarChart.swift
//  BrainTrace
//
//  Created by Huzaifa Suhail on 12/12/2026.
//

import SwiftUI

// Integration: `nonisolated` because the project isolates types to the main actor by default.
nonisolated struct RadarShape: Shape {
    let values: [Double] // 0...100, one per axis

    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = min(rect.width, rect.height) / 2
        var path = Path()
        for (i, value) in values.enumerated() {
            let angle = -Double.pi / 2 + Double(i) * 2 * .pi / Double(values.count)
            let r = radius * CGFloat(value / 100)
            let point = CGPoint(x: center.x + CGFloat(cos(angle)) * r,
                                y: center.y + CGFloat(sin(angle)) * r)
            if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.closeSubpath()
        return path
    }
}

/// Expects exactly 4 subjects in this order: top, right, bottom, left.
struct RadarChart: View {
    let subjects: [SubjectMastery]

    var body: some View {
        if subjects.count == 4 {
            VStack(spacing: 6) {
                label(0)
                HStack {
                    label(3)
                    ZStack {
                        ForEach([1.0, 0.66, 0.33], id: \.self) { scale in
                            RadarShape(values: Array(repeating: 100 * scale, count: 4))
                                .stroke(Color.btTextMuted.opacity(0.3), lineWidth: 1)
                        }
                        RadarShape(values: subjects.map(\.value))
                            .fill(Color.btPrimary.opacity(0.25))
                        RadarShape(values: subjects.map(\.value))
                            .stroke(Color.btPrimary, lineWidth: 2)
                    }
                    .aspectRatio(1, contentMode: .fit)
                    .frame(height: 170)
                    label(1)
                }
                label(2)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(subjects.map { "\($0.name) \(Int($0.value))" }.joined(separator: ", "))
        }
    }

    private func label(_ index: Int) -> some View {
        Text("\(subjects[index].name) \(Int(subjects[index].value))")
            .font(.caption2.weight(.semibold))
            .foregroundStyle(Color.btPrimary)
            .frame(maxWidth: .infinity)
    }
}
