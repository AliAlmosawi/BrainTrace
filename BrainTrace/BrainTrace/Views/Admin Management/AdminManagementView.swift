//
//  AdminManagementView.swift
//  BrainTrace
//
//  Feature 15 · Admin Management (Mujtaba).
//  Figma 21 · "Admin management". Opened from Settings → Admin → Admin management.
//  One page for the admin's three jobs: reports (numbers + link to the review queue),
//  subjects (open or close each one for new rooms) and players (suspend / reinstate).
//

import SwiftUI

struct AdminManagementView: View {
    @State private var stats: AdminStats?
    @State private var isLoading = true
    @State private var errorMessage: String?
    /// The subject an admin is about to close, waiting for a yes.
    @State private var closing: QuizSubject?
    @State private var savingSubject: QuizSubject?
    @State private var subjectError: String?
    @State private var subjects = SubjectSettings.shared

    var body: some View {
        ZStack {
            BrainTraceBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    VStack(alignment: .leading, spacing: 6) {
                        BTEyebrow(text: "ADMIN MANAGEMENT")
                        Text("Keep Brain Trace fair.")
                            .font(.largeTitle).bold()
                            .foregroundStyle(Color.btInk)
                        Text("Reports, subjects and players in one place.")
                            .foregroundStyle(Color.btMuted)
                    }

                    if let errorMessage { BTErrorText(message: errorMessage) }

                    reportsSection
                    subjectsSection
                    playersSection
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
        .alert("Close \(closing?.rawValue ?? "")?", isPresented: Binding(
            get: { closing != nil }, set: { if !$0 { closing = nil } }
        ), presenting: closing) { subject in
            Button("Close \(subject.rawValue)", role: .destructive) { toggle(subject, open: false) }
            Button("Keep it open", role: .cancel) {}
        } message: { subject in
            Text("Nobody can create a new \(subject.rawValue) room until an admin opens it again.")
        }
        .task {
            subjects.startListening()
            await load()
        }
    }

    // MARK: Reports

    private var reportsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            BTSectionTitle(text: "REPORTS")

            VStack(alignment: .leading, spacing: 12) {
                Text("REVIEW QUEUE")
                    .font(.caption).bold()
                    .tracking(1.2)
                    .foregroundStyle(.white.opacity(0.75))
                if isLoading && stats == nil {
                    ProgressView().tint(.white)
                } else {
                    let s = stats ?? AdminStats()
                    Text(s.waiting == 1 ? "1 item waiting" : "\(s.waiting) items waiting")
                        .font(.title2).bold()
                        .foregroundStyle(.white)
                    HStack(spacing: 10) {
                        statTile("\(s.openReports)", "Reports")
                        statTile("\(s.openQuizzes)", "Quizzes")
                        statTile("\(s.approved)", "Approved")
                        statTile("\(s.rejected)", "Rejected")
                    }
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(LinearGradient.btHero))

            if let reasons = stats?.topReasons, !reasons.isEmpty {
                BTRowGroup {
                    Text("Why players report questions")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.btInk)
                    ForEach(reasons, id: \.reason) { entry in
                        HStack {
                            Text(entry.reason.label)
                                .font(.footnote)
                                .foregroundStyle(Color.btInk)
                            Spacer()
                            Text("\(entry.count)")
                                .font(.footnote.bold())
                                .foregroundStyle(Color.btPrimary)
                        }
                    }
                }
            }

            BTRowGroup {
                NavigationLink { AdminQueueView() } label: {
                    BTListRow(icon: "checklist", title: "Open the review queue",
                              subtitle: "Fix reported questions, approve quizzes or send them back")
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func statTile(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.headline).foregroundStyle(.white)
            Text(label).font(.caption2).foregroundStyle(.white.opacity(0.75))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(.white.opacity(0.12)))
        .accessibilityElement(children: .combine)
    }

    // MARK: Subjects

    private var subjectsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            BTSectionTitle(text: "SUBJECTS")
            // Errors sit next to the switches, where the admin is looking.
            if let error = subjectError ?? subjects.loadError {
                BTErrorText(message: error)
            }
            BTRowGroup {
                ForEach(Array(QuizSubject.allCases.enumerated()), id: \.element) { index, subject in
                    if index > 0 { Divider() }
                    subjectRow(subject)
                }
            }
            Text("Closed subjects can't be picked for new rooms. Rooms already running aren't affected.")
                .font(.footnote)
                .foregroundStyle(Color.btMuted)
        }
    }

    private func subjectRow(_ subject: QuizSubject) -> some View {
        let hasQuestions = RoomService.hasQuestions(for: subject)
        return Toggle(isOn: Binding(
            get: { subjects.isOpen(subject) },
            // Closing affects every player, so ask first. Opening doesn't need it.
            set: { open in if open { toggle(subject, open: true) } else { closing = subject } }
        )) {
            VStack(alignment: .leading, spacing: 2) {
                Text(subject.rawValue).bold()
                    .foregroundStyle(Color.btInk)
                Text(!subjects.isOpen(subject) ? "Closed by an admin"
                     : hasQuestions ? "Open for new rooms" : "Open · no approved questions yet")
                    .font(.footnote)
                    .foregroundStyle(Color.btMuted)
            }
        }
        .tint(Color.btPrimary)
        .disabled(savingSubject != nil)
    }

    private func toggle(_ subject: QuizSubject, open: Bool) {
        savingSubject = subject
        subjectError = nil
        Task {
            do {
                try await AdminService.setSubject(subject, open: open)
            } catch {
                subjectError = AdminError(error).localizedDescription
            }
            savingSubject = nil
        }
    }

    // MARK: Players

    private var playersSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            BTSectionTitle(text: "PLAYERS")
            BTRowGroup {
                NavigationLink { AdminPlayersView() } label: {
                    BTListRow(icon: "person.2", title: "Manage players",
                              subtitle: "Search players, suspend or reinstate accounts")
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: Loading

    private func load() async {
        isLoading = true
        do {
            stats = try await AdminService.stats()
            errorMessage = nil
        } catch {
            errorMessage = AdminError(error).localizedDescription
        }
        isLoading = false
    }
}

#Preview {
    NavigationStack { AdminManagementView() }
        .previewEnvironment()
}
