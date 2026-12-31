//
//  AdminPlayersView.swift
//  BrainTrace
//
//  Feature 15 · Admin Management (Mujtaba).
//  Figma 21 · "Admin management · Players". Lists every player with a handle,
//  lets the admin search, suspend a player with a reason, or reinstate them.
//

import SwiftUI
import FirebaseAuth
import FirebaseCore

struct AdminPlayersView: View {
    @State private var players: [PlayerAccount] = []
    @State private var isLoading = true
    @State private var errorMessage: String?
    @State private var search = ""
    @State private var selected: PlayerAccount?

    private var myID: String? {
        FirebaseApp.app() == nil ? nil : Auth.auth().currentUser?.uid
    }

    private var filtered: [PlayerAccount] {
        let query = search.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return players }
        return players.filter { $0.handle.localizedCaseInsensitiveContains(query) }
    }

    private var suspendedCount: Int { players.filter(\.isSuspended).count }
    private var appealCount: Int { players.filter { $0.suspension?.appeal != nil }.count }

    var body: some View {
        ZStack {
            BrainTraceBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 6) {
                        BTEyebrow(text: "ADMIN MANAGEMENT")
                        Text("Players")
                            .font(.largeTitle).bold()
                            .foregroundStyle(Color.btInk)
                        Text(isLoading ? "Loading players…"
                             : "\(players.count) player\(players.count == 1 ? "" : "s") · \(suspendedCount) suspended"
                                + (appealCount == 0 ? "" : " · \(appealCount) appealed"))
                            .foregroundStyle(Color.btMuted)
                    }

                    TextField("Search by handle", text: $search)
                        .btTextFieldStyle()
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()

                    if let errorMessage { BTErrorText(message: errorMessage) }

                    if isLoading {
                        ProgressView().frame(maxWidth: .infinity).padding()
                    } else if errorMessage != nil && players.isEmpty {
                        // Loading failed: the error above explains it; don't claim there are no players.
                        Button("Try again") { Task { await load() } }
                            .buttonStyle(BTSecondaryButtonStyle())
                    } else if filtered.isEmpty {
                        Text(players.isEmpty ? "No players have picked a handle yet." : "No player matches \"\(search)\".")
                            .font(.footnote)
                            .foregroundStyle(Color.btMuted)
                    } else {
                        BTRowGroup {
                            ForEach(Array(filtered.enumerated()), id: \.element.id) { index, player in
                                if index > 0 { Divider() }
                                playerRow(player)
                            }
                        }
                    }

                    Text("Players appear here once they choose a handle. A suspended player can't use the app until you reinstate them.")
                        .font(.footnote)
                        .foregroundStyle(Color.btMuted)
                }
                .btReadableWidth()
                .padding()
                .padding(.bottom, 40)
            }
            .refreshable { await load() }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("Brain Trace").font(.headline)
                    .foregroundStyle(Color.btInk)
            }
        }
        .sheet(item: $selected) { player in
            PlayerActionSheet(player: player, isMe: player.id == myID) {
                Task { await load() }
            }
        }
        .task { await load() }
    }

    private func playerRow(_ player: PlayerAccount) -> some View {
        Button { selected = player } label: {
            HStack(spacing: 12) {
                Image(systemName: player.isSuspended ? "person.crop.circle.badge.xmark" : "person.crop.circle")
                    .font(.title3)
                    .foregroundStyle(player.isSuspended ? Color.bpRoseText : Color.btPrimary)
                    .frame(width: 34, height: 34)
                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(player.isSuspended ? Color.bpRose : Color.btCardTint))
                VStack(alignment: .leading, spacing: 2) {
                    Text(player.handle + (player.id == myID ? " (you)" : ""))
                        .bold()
                        .foregroundStyle(Color.btInk)
                    Text(player.suspension.map { "Suspended · \($0.reason.label)" + ($0.appeal == nil ? "" : " · Appealed") } ?? "Active")
                        .font(.footnote)
                        .foregroundStyle(player.isSuspended ? Color.bpRoseText : Color.btMuted)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.footnote)
                    .foregroundStyle(Color.btMuted)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func load() async {
        isLoading = players.isEmpty
        do {
            players = try await AdminService.players()
            errorMessage = nil
        } catch {
            errorMessage = AdminError(error).localizedDescription
        }
        isLoading = false
    }
}

// MARK: - Suspend / reinstate

private struct PlayerActionSheet: View {
    let player: PlayerAccount
    let isMe: Bool
    let onDone: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var reason: SuspensionReason?      // the admin has to choose
    @State private var note = ""
    @State private var isSaving = false
    @State private var errorMessage: String?
    @State private var confirmReinstate = false
    @State private var confirmSuspend = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 6) {
                        BTEyebrow(text: player.isSuspended ? "SUSPENDED PLAYER" : "PLAYER")
                        Text(player.handle)
                            .font(.title).bold()
                            .foregroundStyle(Color.btInk)
                    }

                    if let suspension = player.suspension {
                        suspendedDetails(suspension)
                    } else if isMe {
                        Text("This is your own account. Admins can't suspend themselves.")
                            .foregroundStyle(Color.btMuted)
                    } else {
                        suspendForm
                    }

                    if let errorMessage { BTErrorText(message: errorMessage) }
                }
                .btReadableWidth()
                .padding()
            }
            .background(BrainTraceBackground())
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .disabled(isSaving)
                }
            }
            .alert("Suspend \(player.handle)?", isPresented: $confirmSuspend) {
                Button("Suspend", role: .destructive) { suspend() }
                Button("Cancel", role: .cancel) { }
            } message: {
                Text("Reason: \(reason?.label ?? ""). They'll be locked out straight away, until an admin reinstates them.")
            }
            .alert("Reinstate \(player.handle)?", isPresented: $confirmReinstate) {
                Button("Reinstate") { reinstate() }
                Button("Cancel", role: .cancel) { }
            } message: {
                Text("They'll be able to use Brain Trace again straight away.")
            }
        }
        .interactiveDismissDisabled(isSaving)
        .presentationDetents([.large])   // full height so the note and button are visible
    }

    private var suspendForm: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Suspending a player locks them out of the app until an admin reinstates them.")
                .foregroundStyle(Color.btMuted)

            BTSectionTitle(text: "REASON")
            BTRowGroup {
                ForEach(SuspensionReason.allCases) { option in
                    Button { reason = option } label: {
                        HStack {
                            Text(option.label).foregroundStyle(Color.btInk)
                            Spacer()
                            if reason == option {
                                Image(systemName: "checkmark").foregroundStyle(Color.btPrimary)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(reason == option ? .isSelected : [])
                }
            }

            BTSectionTitle(text: "NOTE FOR THE PLAYER (OPTIONAL)")
            TextField("e.g. Repeated offensive room names", text: $note, axis: .vertical)
                .lineLimit(2...4)
                .btTextFieldStyle()

            Button(role: .destructive) { confirmSuspend = true } label: {
                if isSaving { ProgressView().tint(.btActionInk) } else { Text("Suspend player") }
            }
            .buttonStyle(BTPrimaryButtonStyle())
            .disabled(isSaving || reason == nil)
            .opacity(reason == nil ? 0.5 : 1)
            if reason == nil {
                Text("Choose a reason first.")
                    .font(.footnote)
                    .foregroundStyle(Color.btMuted)
            }
        }
    }

    private func suspendedDetails(_ suspension: Suspension) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            BTRowGroup {
                Label(suspension.reason.label, systemImage: "exclamationmark.octagon")
                    .foregroundStyle(Color.bpRoseText)
                if !suspension.note.isEmpty {
                    Text("\"\(suspension.note)\"")
                        .font(.footnote)
                        .foregroundStyle(Color.btInk)
                }
                Text("Since \(suspension.createdAt.formatted(date: .abbreviated, time: .shortened))")
                    .font(.footnote)
                    .foregroundStyle(Color.btMuted)
            }

            if let appeal = suspension.appeal {
                BTSectionTitle(text: "THEIR MESSAGE")
                BTRowGroup {
                    Text("\"\(appeal)\"")
                        .foregroundStyle(Color.btInk)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }

            Button { confirmReinstate = true } label: {
                if isSaving { ProgressView().tint(.btActionInk) } else { Text("Reinstate player") }
            }
            .buttonStyle(BTPrimaryButtonStyle())
            .disabled(isSaving)
        }
    }

    private func suspend() {
        guard let reason else { return }
        run { try await AdminService.suspend(player, reason: reason, note: note) }
    }

    private func reinstate() {
        run { try await AdminService.reinstate(player) }
    }

    private func run(_ action: @escaping () async throws -> Void) {
        isSaving = true
        errorMessage = nil
        Task {
            do {
                try await action()
                onDone()
                dismiss()
            } catch {
                errorMessage = AdminError(error).localizedDescription
            }
            isSaving = false
        }
    }
}

#Preview {
    NavigationStack { AdminPlayersView() }
        .previewEnvironment()
}
