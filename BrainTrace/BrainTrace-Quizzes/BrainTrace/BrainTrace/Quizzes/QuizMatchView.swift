//
//  QuizMatchView.swift
//  BrainTrace
//
//  Created by BP-36-201-06 on 19/12/2026.
//

import SwiftUI
import Combine

private let quizLetters = ["A", "B", "C", "D"]

private enum QuizOptionState { case normal, selected, correct, wrong }

private struct QuizOptionRow: View {
    let letter: String
    let text: String
    let state: QuizOptionState

    private var highlighted: Bool { state != .normal }
    private var accent: Color {
        state == .wrong ? Color(red: 0.72, green: 0.27, blue: 0.27) : .btButtonGreen
    }

    var body: some View {
        HStack(spacing: 12) {
            Text(letter)
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(highlighted ? .white : .btTealText)
                .frame(width: 26, height: 26)
                .background(
                    RoundedRectangle(cornerRadius: 7)
                        .fill(highlighted ? accent : Color.btMintFill)
                )

            Text(text)
                .font(.system(size: 15))
                .foregroundColor(.btInk)
                .multilineTextAlignment(.leading)

            Spacer(minLength: 0)

            if state == .correct {
                Image(systemName: "checkmark.circle.fill").foregroundColor(.btButtonGreen)
            }
            if state == .wrong {
                Image(systemName: "xmark.circle.fill").foregroundColor(accent)
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color.white))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(accent, lineWidth: highlighted ? 2 : 0)
        )
    }
}

private struct QuizProgressBar: View {
    let value: Double

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.btTealText.opacity(0.15))
                Capsule().fill(Color.btButtonGreen)
                    .frame(width: geo.size.width * min(max(value, 0), 1))
            }
        }
        .frame(height: 4)
    }
}

private func tierName(_ level: Int) -> String {
    switch level {
    case 1: return "Foundation tier"
    case 2: return "Core tier"
    default: return "High tier"
    }
}

// MARK: - The match

struct QuizMatchView: View {
    @Binding var path: [PlayRoute]
    @EnvironmentObject private var quiz: QuizStore

    @State private var index = 0
    @State private var selected: Int?
    @State private var locked = false
    @State private var showHint = false
    @State private var showExit = false
    @State private var questionStart = Date()
    @State private var now = Date()
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var elapsed: Int { max(0, Int(now.timeIntervalSince(questionStart))) }
    private var remaining: Int { max(0, QuizScoring.secondsPerQuestion - elapsed) }
    private var isPractice: Bool { quiz.room?.isPractice ?? false }

    var body: some View {
        ZStack {
            AppBackground()

            VStack(spacing: 0) {
                RoomHeader(onBack: { showExit = true },
                           trailingTitle: "Exit",
                           trailingAction: { showExit = true })

                if let room = quiz.room, room.questions.indices.contains(index) {
                    content(room, room.questions[index])
                } else {
                    Spacer()
                }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
        .onReceive(timer) { date in
            now = date
            guard !isPractice, !locked, remaining == 0,
                  let room = quiz.room, room.questions.indices.contains(index) else { return }
            lock(room.questions[index], choice: selected ?? -1)      // out of time
        }
        .confirmationDialog(isPractice ? "Stop practising?" : "Leave this match?",
                            isPresented: $showExit, titleVisibility: .visible) {
            Button(isPractice ? "Stop" : "Leave match", role: .destructive) {
                quiz.leaveRoom()
                path.removeAll()
            }
            Button("Keep playing", role: .cancel) {}
        } message: {
            Text(isPractice ? "Your progress in this round is dropped."
                            : "Your place in the room is released and your score is dropped.")
        }
    }

    // MARK: Layout

    @ViewBuilder
    private func content(_ room: QuizRoom, _ q: QuizQuestion) -> some View {
        let standings = QuizScoring.standings(room: room, yourAnswers: quiz.answers,
                                              completed: index, currentElapsed: elapsed)
        let answeredCount = standings.filter(\.hasAnswered).count
        let allAnswered = answeredCount == standings.count
        let picked = quiz.answers[q.id] ?? -1
        let total = room.questions.count
        let isLast = index + 1 >= total

        VStack(spacing: 0) {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    titleBlock(room, q, picked: picked, total: total)
                    scoreboard(standings)

                    if locked {
                        lockedBody(q, picked: picked, standings: standings,
                                   answeredCount: answeredCount, showStandings: !room.isPractice)
                    } else {
                        questionBody(room, q)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 12)
            }

            VStack(spacing: 10) {
                if !locked {
                    Button("Lock in answer") { lock(q, choice: selected ?? -1) }
                        .buttonStyle(BTButtonStyle())
                        .disabled(selected == nil)
                        .opacity(selected == nil ? 0.5 : 1)
                } else if allAnswered || remaining == 0 {
                    Button(isLast ? "Finish Quiz" : "Next Question") { next(room) }
                        .buttonStyle(BTButtonStyle())
                } else {
                    Text("Waiting for players...")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.gray)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .background(RoundedRectangle(cornerRadius: 16).fill(Color.black.opacity(0.06)))
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 12)
        }
    }

    private func titleBlock(_ room: QuizRoom, _ q: QuizQuestion, picked: Int, total: Int) -> some View {
        let title: String
        if !locked {
            title = "Trust your reasoning"
        } else if picked == q.correctIndex {
            title = "A well-reasoned choice"
        } else if picked == -1 {
            title = "Time's up"
        } else {
            title = "Worth a second look"
        }

        let place = room.isPractice ? "Practice round" : "Room \(room.code)"
        let subtitle = locked
            ? "Question \(index + 1) of \(total) · Answer locked"
            : "Question \(index + 1) of \(total) · \(place)"

        return VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 30, weight: .semibold))
                .foregroundColor(.btInk)
            Text(subtitle)
                .font(.subheadline)
                .foregroundColor(.gray)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 8)
    }

    private func scoreboard(_ standings: [QuizStanding]) -> some View {
        HStack(spacing: 18) {
            ForEach(standings.prefix(3)) { standing in
                HStack(spacing: 4) {
                    Text(standing.name)
                        .foregroundColor(.gray)
                    Text("\(standing.points)")
                        .fontWeight(.semibold)
                        .foregroundColor(.btInk)
                }
                .font(.system(size: 12))
                .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
    }

    private func badgeText(_ room: QuizRoom, _ q: QuizQuestion) -> String {
        q.isCustom
            ? "\(room.displayTopic) · Custom".uppercased()
            : "\(q.subject.rawValue) · \(tierName(q.level))".uppercased()
    }

    private func questionBody(_ room: QuizRoom, _ q: QuizQuestion) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                BadgePill(text: badgeText(room, q), style: .mint)
                Spacer()
                if room.isPractice {
                    Text("No timer")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.gray)
                } else {
                    Text(clockText(remaining))
                        .font(.system(size: 16, weight: .medium))
                        .monospacedDigit()
                        .foregroundColor(remaining <= 10 ? .red : .btInk)
                }
            }

            QuizProgressBar(value: Double(index + 1) / Double(room.questions.count))

            Text(q.text)
                .font(.system(size: 20, weight: .semibold))
                .foregroundColor(.btInk)
                .fixedSize(horizontal: false, vertical: true)

            Text(q.isCustom ? "Written by the host" : "Question bank · \(q.topic)")
                .font(.system(size: 11))
                .foregroundColor(.gray)

            VStack(spacing: 10) {
                ForEach(Array(q.options.enumerated()), id: \.offset) { i, option in
                    Button {
                        selected = i
                    } label: {
                        QuizOptionRow(letter: quizLetters[i], text: option,
                                      state: selected == i ? .selected : .normal)
                    }
                    .buttonStyle(.plain)
                }
            }

            if showHint && !q.hint.isEmpty {
                Text(q.hint)
                    .font(.system(size: 13))
                    .foregroundColor(.btInk)
                    .btCard(fill: .btMintFill)
            }

            HStack {
                if !q.hint.isEmpty {
                    Button {
                        showHint.toggle()
                    } label: {
                        Text("✦ AI Hint")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(.btTealText)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(Color.btMintFill))
                    }
                    .buttonStyle(.plain)
                }

                Spacer()

                if !q.isCustom {
                    Text("Level \(q.level) · Limits \(room.lowestLevel)–\(room.ceiling)")
                        .font(.system(size: 11))
                        .foregroundColor(.gray)
                }
            }
        }
    }

    private func lockedBody(_ q: QuizQuestion, picked: Int, standings: [QuizStanding],
                            answeredCount: Int, showStandings: Bool) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            if q.options.indices.contains(picked) {
                QuizOptionRow(letter: quizLetters[picked], text: q.options[picked],
                              state: picked == q.correctIndex ? .correct : .wrong)
            }

            if picked != q.correctIndex {
                Text(picked == -1 ? "Time ran out. The correct answer was:" : "The correct answer was:")
                    .font(.system(size: 12))
                    .foregroundColor(.gray)
                QuizOptionRow(letter: quizLetters[q.correctIndex], text: q.options[q.correctIndex],
                              state: .correct)
            }

            if !q.why.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Why it works")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.btInk)
                    Text(q.why)
                        .font(.system(size: 13))
                        .foregroundColor(.btInk)
                }
                .btCard(fill: .btMintFill)
            }

            if !q.purpose.isEmpty {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: "book")
                        .foregroundColor(.btTealText)
                        .frame(width: 34, height: 34)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color.btMintFill))
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Learning with real purpose")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(.btInk)
                        Text(q.purpose)
                            .font(.system(size: 12))
                            .foregroundColor(.gray)
                    }
                }
                .btCard()
            }

            if showStandings {
                HStack {
                    Text("Live standings")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(.btInk)
                    Spacer()
                    Text("\(answeredCount) of \(standings.count) answered")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.btTealText)
                }

                VStack(spacing: 12) {
                    ForEach(standings) { standing in
                        HStack {
                            Text(standing.name)
                                .font(.system(size: 14, weight: standing.isYou ? .semibold : .regular))
                                .foregroundColor(.btInk)
                            Spacer()
                            Text("\(standing.points) pts")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(.btTealText)
                        }
                    }
                }
                .btCard()
            }
        }
    }

    // MARK: Actions

    private func lock(_ q: QuizQuestion, choice: Int) {
        guard !locked else { return }
        locked = true
        quiz.lockAnswer(q, choice: choice)
    }

    private func next(_ room: QuizRoom) {
        if index + 1 >= room.questions.count {
            quiz.finishMatch()              // PlayView then shows the final standings
        } else {
            index += 1
            selected = nil
            locked = false
            showHint = false
            questionStart = Date()
            now = Date()
        }
    }
}

// MARK: - Final standings

struct QuizResultsView: View {
    @Binding var path: [PlayRoute]
    @EnvironmentObject private var quiz: QuizStore

    var body: some View {
        ZStack {
            AppBackground()

            VStack(spacing: 0) {
                RoomHeader()

                if let room = quiz.room {
                    let standings = QuizScoring.standings(room: room, yourAnswers: quiz.answers,
                                                          completed: room.questions.count,
                                                          currentElapsed: nil)
                    let you = standings.first { $0.isYou }
                    let correct = room.questions.filter { quiz.answers[$0.id] == $0.correctIndex }.count

                    ScrollView(showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 16) {
                            VStack(alignment: .leading, spacing: 8) {
                                Text(room.isPractice
                                     ? "\(room.displayTopic) · Practice round"
                                     : "\(room.displayTopic) · Room \(room.code)")
                                    .font(.subheadline)
                                    .foregroundColor(.gray)
                                Text(room.isPractice
                                     ? "\(room.subject.rawValue) · Practice round"
                                     : "\(room.subject.rawValue) · Room \(room.code)")
                                    .font(.subheadline)
                                    .foregroundColor(.gray)
                            }
                            .padding(.top, 8)

                            if let you {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(you.rank == 1 && !room.isPractice ? "You came first" : "You finished #\(you.rank)")
                                        .font(.system(size: 22, weight: .semibold))
                                        .foregroundColor(.btInk)
                                    Text("\(you.points) points · \(correct) of \(room.questions.count) correct")
                                        .font(.system(size: 13))
                                        .foregroundColor(.gray)
                                }
                                .btCard(fill: .btMintFill)
                            }

                            VStack(spacing: 14) {
                                ForEach(standings) { standing in
                                    HStack(spacing: 12) {
                                        Text("\(standing.rank)")
                                            .font(.system(size: 12))
                                            .foregroundColor(.gray)
                                            .frame(width: 22)
                                        QuizAvatar(name: standing.name)
                                        Text(standing.name)
                                            .font(.system(size: 14, weight: standing.isYou ? .semibold : .regular))
                                            .foregroundColor(.btInk)
                                        Spacer()
                                        Text("\(standing.points) pts")
                                            .font(.system(size: 14, weight: .semibold))
                                            .foregroundColor(.btInk)
                                    }
                                }
                            }
                            .btCard()
                        }
                        .padding(.horizontal, 20)
                        .padding(.bottom, 12)
                    }
                } else {
                    Spacer()
                }

                Button("Back to Play") {
                    quiz.leaveRoom()
                    path.removeAll()
                }
                .buttonStyle(BTButtonStyle())
                .padding(.horizontal, 20)
                .padding(.bottom, 12)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
    }
}
