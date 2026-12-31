//
//  BracketTreeView.swift
//  BrainTrace
//
//  The knockout drawn as branches: each round is a column of groups, and lines join
//  every group to the group its winner plays in next, all the way to the final.
//  Rounds that aren't drawn yet are shown as empty slots ("Winner of G1").
//

import SwiftUI

// MARK: - Model

struct BracketNode: Identifiable {
    let column: Int
    let index: Int
    /// nil while the round hasn't been drawn yet.
    let group: MatchGroup?
    let round: TournamentRound?
    /// Groups in the previous column whose winners play here.
    let children: [Int]
    let title: String

    var id: String { "\(column)-\(index)" }
}

struct BracketColumn {
    let title: String
    let nodes: [BracketNode]
}

enum BracketTree {
    /// Every round, drawn or still to come.
    static func columns(for t: Tournament, joinedCount: Int) -> [BracketColumn] {
        var columns: [BracketColumn] = []

        if t.rounds.isEmpty {
            // Not drawn yet: show the shape the bracket will have.
            let first = BracketDraw.chunks(count: max(joinedCount, 2), size: t.groupSize)
            columns.append(BracketColumn(title: "Round 1", nodes: first.indices.map {
                BracketNode(column: 0, index: $0, group: nil, round: nil, children: [], title: "Group \($0 + 1)")
            }))
        }

        for (c, round) in t.rounds.enumerated() {
            let previous = c > 0 ? t.rounds[c - 1] : nil
            let nodes = round.groups.enumerated().map { i, group -> BracketNode in
                var children: [Int] = []
                if let previous {
                    children = previous.groups.indices.filter { j in
                        previous.groups[j].winnerID.map(group.playerIDs.contains) ?? false
                    }
                }
                return BracketNode(column: c, index: i, group: group, round: round, children: children,
                                   title: round.isFinal ? "Final" : "Group \(i + 1)")
            }
            columns.append(BracketColumn(title: t.roundName(round), nodes: nodes))
        }

        // Rounds still to come: neighbouring winners meet (same rule as the real draw).
        if t.rounds.last?.isFinal != true || t.rounds.isEmpty {
            while let last = columns.last, last.nodes.count > 1 {
                let c = columns.count
                let parts = BracketDraw.chunks(count: last.nodes.count, size: t.groupSize)
                let nodes = parts.enumerated().map { i, part in
                    BracketNode(column: c, index: i, group: nil, round: nil, children: part,
                                title: parts.count == 1 ? "Final" : "Group \(i + 1)")
                }
                columns.append(BracketColumn(title: "", nodes: nodes))
            }
        }

        // Name the columns still to come: Final, Semi-final, Round n.
        return columns.enumerated().map { c, column in
            guard column.title.isEmpty else { return column }
            let next = c + 1 < columns.count ? columns[c + 1].nodes.count : 0
            let title = column.nodes.count == 1 ? "Final" : next == 1 ? "Semi-final" : "Round \(c + 1)"
            return BracketColumn(title: title, nodes: column.nodes)
        }
    }
}

// MARK: - View

struct BracketTreeView: View {
    let tournament: Tournament
    /// Scrolls to your group when the bracket opens.
    var focusOnYou = true

    @Environment(TournamentStore.self) private var store

    private let nodeWidth: CGFloat = 176
    private let columnGap: CGFloat = 46
    private let rowGap: CGFloat = 14
    private let headerHeight: CGFloat = 34
    private let rowHeight: CGFloat = 24

    private var slots: Int {
        max(tournament.groupSize, tournament.rounds.flatMap(\.groups).map(\.playerIDs.count).max() ?? 0)
    }
    private var nodeHeight: CGFloat { 34 + CGFloat(slots) * rowHeight }

    var body: some View {
        let columns = BracketTree.columns(for: tournament, joinedCount: store.joinedPlayerIDs(in: tournament).count)
        let centers = layout(columns)
        let champion = tournament.championID
        let width = CGFloat(columns.count) * (nodeWidth + columnGap) + (champion != nil ? 150 : 0)
        let height = headerHeight + CGFloat(columns.first?.nodes.count ?? 1) * (nodeHeight + rowGap)

        ScrollViewReader { proxy in
            ScrollView([.horizontal, .vertical], showsIndicators: false) {
                ZStack(alignment: .topLeading) {
                    connectors(columns, centers, champion: champion)

                    ForEach(Array(columns.enumerated()), id: \.offset) { c, column in
                        Text(column.title.uppercased())
                            .btFont(size: 11, weight: .bold)
                            .foregroundColor(.btTealText)
                            .frame(width: nodeWidth)
                            .position(x: x(c) + nodeWidth / 2, y: headerHeight / 2)

                        ForEach(column.nodes) { node in
                            nodeView(node, columns: columns)
                                .frame(width: nodeWidth, height: nodeHeight, alignment: .top)
                                .position(x: x(c) + nodeWidth / 2, y: centers[node.id] ?? 0)
                                .id(node.id)
                        }
                    }

                    if let champion, let last = columns.last?.nodes.first {
                        championBadge(champion)
                            .frame(width: 130)
                            .position(x: x(columns.count) + 65, y: centers[last.id] ?? 0)
                    }
                }
                .frame(width: width, height: height, alignment: .topLeading)
                .padding(16)
            }
            .onAppear {
                guard focusOnYou, let me = store.currentUserID,
                      let mine = columns.reversed().lazy.flatMap(\.nodes).first(where: { $0.group?.playerIDs.contains(me) == true })
                else { return }
                proxy.scrollTo(mine.id, anchor: .center)
            }
        }
    }

    // MARK: Layout

    private func x(_ column: Int) -> CGFloat { CGFloat(column) * (nodeWidth + columnGap) }

    /// First column stacked top to bottom; every later group sits level with the groups feeding it.
    private func layout(_ columns: [BracketColumn]) -> [String: CGFloat] {
        var centers: [String: CGFloat] = [:]
        for (c, column) in columns.enumerated() {
            var fallback = headerHeight + nodeHeight / 2
            for node in column.nodes {
                let childCenters = node.children.compactMap { centers["\(c - 1)-\($0)"] }
                let y: CGFloat
                if c == 0 || childCenters.isEmpty {
                    y = c == 0 ? headerHeight + nodeHeight / 2 + CGFloat(node.index) * (nodeHeight + rowGap) : fallback
                } else {
                    y = childCenters.reduce(0, +) / CGFloat(childCenters.count)
                }
                centers[node.id] = y
                fallback = y + nodeHeight + rowGap
            }
        }
        return centers
    }

    private func connectors(_ columns: [BracketColumn], _ centers: [String: CGFloat], champion: String?) -> some View {
        Canvas { context, _ in
            for (c, column) in columns.enumerated() where c > 0 {
                for node in column.nodes {
                    guard let end = centers[node.id] else { continue }
                    for child in node.children {
                        guard let start = centers["\(c - 1)-\(child)"] else { continue }
                        let decided = columns[c - 1].nodes[child].round?.isClosed == true
                        var path = Path()
                        let sx = x(c - 1) + nodeWidth, ex = x(c), mid = sx + columnGap / 2
                        path.move(to: CGPoint(x: sx, y: start))
                        path.addLine(to: CGPoint(x: mid, y: start))
                        path.addLine(to: CGPoint(x: mid, y: end))
                        path.addLine(to: CGPoint(x: ex, y: end))
                        context.stroke(path, with: .color(decided ? Color.btButtonGreen : Color.btMuted.opacity(0.35)),
                                       style: StrokeStyle(lineWidth: decided ? 2.5 : 1.5, lineCap: .round, lineJoin: .round))
                    }
                }
            }
            if champion != nil, let last = columns.last?.nodes.first, let y = centers[last.id] {
                var path = Path()
                path.move(to: CGPoint(x: x(columns.count - 1) + nodeWidth, y: y))
                path.addLine(to: CGPoint(x: x(columns.count), y: y))
                context.stroke(path, with: .color(.btWarm), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            }
        }
    }

    // MARK: Pieces

    @ViewBuilder
    private func nodeView(_ node: BracketNode, columns: [BracketColumn]) -> some View {
        let me = store.currentUserID ?? ""
        let isMine = node.group?.playerIDs.contains(me) == true
        let isLive = node.round.map { !$0.isClosed && $0.startedAt <= Date() } ?? false

        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Text(node.title.uppercased())
                    .btFont(size: 9, weight: .bold)
                    .foregroundColor(isMine ? .btTealText : .btMuted)
                if isMine {
                    Text("YOUR GROUP")
                        .btFont(size: 8, weight: .bold)
                        .foregroundColor(Color.btOnPrimary)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Color.btButtonGreen))
                }
                Spacer(minLength: 0)
                if isLive {
                    Circle().fill(Color.btDanger).frame(width: 6, height: 6)
                    Text("LIVE").btFont(size: 9, weight: .bold).foregroundColor(.btDanger)
                } else if node.round?.isClosed == true {
                    Image(systemName: "checkmark.circle.fill")
                        .btFont(size: 10)
                        .foregroundColor(.btButtonGreen)
                }
            }

            if let group = node.group, let round = node.round {
                let ranking = store.ranking(of: group, in: round, of: tournament)
                ForEach(ranking, id: \.self) { id in
                    playerRow(id, group: group, round: round)
                }
            } else if node.children.isEmpty {
                ForEach(0..<min(slots, tournament.groupSize), id: \.self) { _ in
                    placeholderRow("Drawn at the start")
                }
            } else {
                ForEach(node.children, id: \.self) { child in
                    placeholderRow("Winner of \(columns[node.column - 1].nodes[child].title)")
                }
            }
        }
        .padding(10)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: 14).fill(Color.btSurface)
                if isMine { RoundedRectangle(cornerRadius: 14).fill(Color.btButtonGreen.opacity(0.12)) }
            }
            .shadow(color: .btShadow, radius: 4, y: 2)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(isMine ? Color.btButtonGreen : isLive ? Color.btDanger.opacity(0.4) : .clear,
                        lineWidth: isMine ? 2 : 1.5)
        )
    }

    private func playerRow(_ id: String, group: MatchGroup, round: TournamentRound) -> some View {
        let score = store.score(of: id, in: round, of: tournament)
        let isWinner = round.isClosed && group.winnerID == id
        let isOut = round.isClosed && !isWinner
        let isYou = id == store.currentUserID

        return HStack(spacing: 6) {
            if isWinner {
                Image(systemName: round.isFinal ? "crown.fill" : "arrowtriangle.right.fill")
                    .btFont(size: 9)
                    .foregroundColor(round.isFinal ? .btWarm : .btButtonGreen)
            }
            Text(isYou ? "You" : store.name(of: id))
                .btFont(size: 12, weight: isYou || isWinner ? .bold : .regular)
                .foregroundColor(.btInk)
                .lineLimit(1)
            Spacer(minLength: 4)
            Text(group.isBye ? "bye" : round.startedAt > Date() ? "–" : "\(score.points)")
                .btFont(size: 11, weight: .semibold)
                .monospacedDigit()
                .foregroundColor(isWinner ? .btTealText : .btMuted)
        }
        .frame(height: rowHeight - 4)
        .opacity(isOut ? 0.45 : 1)
        .strikethrough(isOut && !round.isFinal, color: .btMuted)
    }

    private func placeholderRow(_ text: String) -> some View {
        Text(text)
            .btFont(size: 11)
            .foregroundColor(.btMuted.opacity(0.8))
            .lineLimit(1)
            .frame(maxWidth: .infinity, minHeight: rowHeight - 4, alignment: .leading)
            .padding(.horizontal, 6)
            .background(RoundedRectangle(cornerRadius: 6).strokeBorder(Color.btMuted.opacity(0.25), style: StrokeStyle(lineWidth: 1, dash: [3, 3])))
    }

    private func championBadge(_ id: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: "trophy.fill")
                .btFont(size: 30)
                .foregroundColor(.btWarm)
            Text("CHAMPION")
                .btFont(size: 9, weight: .bold)
                .foregroundColor(.btWarmText)
            Text(id == store.currentUserID ? "You" : store.name(of: id))
                .btFont(size: 14, weight: .bold)
                .foregroundColor(.btInk)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(12)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 16).fill(Color.btLavenderFill))
    }
}

#Preview("Bracket branches") {
    let store = TournamentStore.previewBracket()
    ZStack {
        AppBackground()
        if let t = store.tournaments.first {
            BracketTreeView(tournament: t)
                .environment(store)
        }
    }
    .previewEnvironment()
}
