//
//  CompletedFilterBar.swift
//  BrainTrace
//
//  Search and filters for the Completed tab of Tournaments.
//

import SwiftUI

// MARK: - Filters

struct CompletedFilters: Equatable {
    enum Subject: Hashable {
        case all, quiz(QuizSubject), others

        static var allCases: [Subject] { [.all] + QuizSubject.allCases.map { .quiz($0) } + [.others] }

        var title: String {
            switch self {
            case .all: "All subjects"
            case .quiz(let subject): subject.rawValue
            case .others: "Others"
            }
        }
    }

    enum Format: Int, CaseIterable {
        case all = 0, duels = 2, trios = 3, groups = 4

        var title: String {
            switch self {
            case .all: "All formats"
            case .duels: "Quick duels"
            case .trios: "Trio clash"
            case .groups: "Classic groups"
            }
        }
    }

    enum Sort: CaseIterable {
        case newest, oldest, mostPlayers, name

        var title: String {
            switch self {
            case .newest: "Newest first"
            case .oldest: "Oldest first"
            case .mostPlayers: "Most players"
            case .name: "Name A–Z"
            }
        }
    }

    var text = ""
    var subject: Subject = .all
    var format: Format = .all
    var sort: Sort = .newest
    var onlyMine = false

    /// True when anything differs from the defaults (shows the Reset chip).
    var isActive: Bool { self != CompletedFilters() }

    /// Narrows and orders the tournaments. `isMine` decides the "Made by me" / "Joined" chip.
    func apply(to tournaments: [Tournament], now: Date = Date(),
               isMine: (Tournament) -> Bool) -> [Tournament] {
        let query = text.trimmingCharacters(in: .whitespaces)

        let kept = tournaments.filter { t in
            guard t.phase(at: now) == .ended else { return false }

            switch subject {
            case .all: break
            case .quiz(let s): guard t.subject == s.rawValue else { return false }
            case .others: guard t.isCustomSubject else { return false }
            }

            if format != .all, t.groupSize != format.rawValue { return false }

            if onlyMine, !isMine(t) { return false }

            guard !query.isEmpty else { return true }
            return [t.title, t.topic, t.subject, t.sdg, t.summary, t.inviteCode]
                .contains { $0.localizedCaseInsensitiveContains(query) }
        }

        switch sort {
        case .newest: return kept.sorted { $0.startsAt > $1.startsAt }
        case .oldest: return kept.sorted { $0.startsAt < $1.startsAt }
        case .mostPlayers: return kept.sorted { $0.participantCount > $1.participantCount }
        case .name: return kept.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
        }
    }
}

// MARK: - Bar

struct CompletedFilterBar: View {
    @Binding var filters: CompletedFilters
    let resultCount: Int
    /// "Made by me" for admins, "Joined" for players.
    let mineTitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            searchField

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    menuChip(filters.subject.title, icon: "books.vertical",
                             isOn: filters.subject != .all) {
                        Picker("Subject", selection: $filters.subject) {
                            ForEach(CompletedFilters.Subject.allCases, id: \.self) { Text($0.title).tag($0) }
                        }
                    }
                    menuChip(filters.format.title, icon: "person.2",
                             isOn: filters.format != .all) {
                        Picker("Format", selection: $filters.format) {
                            ForEach(CompletedFilters.Format.allCases, id: \.self) { Text($0.title).tag($0) }
                        }
                    }
                    menuChip(filters.sort.title, icon: "arrow.up.arrow.down",
                             isOn: filters.sort != .newest) {
                        Picker("Sort", selection: $filters.sort) {
                            ForEach(CompletedFilters.Sort.allCases, id: \.self) { Text($0.title).tag($0) }
                        }
                    }

                    Button {
                        filters.onlyMine.toggle()
                    } label: {
                        chipLabel(mineTitle, icon: filters.onlyMine ? "checkmark" : "person.crop.circle",
                                  isOn: filters.onlyMine, showsChevron: false)
                    }
                    .buttonStyle(.plain)

                    if filters.isActive {
                        Button {
                            filters = CompletedFilters()
                        } label: {
                            Text("Reset")
                                .btFont(size: 13, weight: .semibold)
                                .foregroundColor(.btDanger)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 8)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 4) // room for the chip shadows
            }
            .scrollClipDisabled()

            Text("\(resultCount) \(resultCount == 1 ? "tournament" : "tournaments") · Removed \(TournamentStore.keepDays) days after they end")
                .btFont(size: 12)
                .foregroundColor(.btMuted)
        }
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundColor(.btMuted)
            TextField("Search by name, topic or code", text: $filters.text)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .foregroundColor(.btInk)
            if !filters.text.isEmpty {
                Button {
                    filters.text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.btMuted)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .btFont(size: 15)
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.btSurface)
                .btSoftShadow(radius: 4, y: 2)
        )
    }

    private func menuChip<Content: View>(_ title: String, icon: String, isOn: Bool,
                                         @ViewBuilder content: () -> Content) -> some View {
        Menu {
            content()
        } label: {
            chipLabel(title, icon: icon, isOn: isOn, showsChevron: true)
        }
        .buttonStyle(.plain)
    }

    private func chipLabel(_ title: String, icon: String, isOn: Bool, showsChevron: Bool) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .btFont(size: 11, weight: .semibold)
            Text(title)
                .btFont(size: 13, weight: .semibold)
                .lineLimit(1)
            if showsChevron {
                Image(systemName: "chevron.down")
                    .btFont(size: 9, weight: .bold)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .foregroundColor(isOn ? Color.btTealText : Color.btInk)
        .background(
            Capsule().fill(isOn ? Color.btMintFill : Color.btSurface)
                .btSoftShadow(radius: 4, y: 2)
        )
    }
}

#Preview {
    @Previewable @State var filters = CompletedFilters()
    CompletedFilterBar(filters: $filters, resultCount: 12, mineTitle: "Made by me")
        .padding()
        .background(AppBackground())
}
