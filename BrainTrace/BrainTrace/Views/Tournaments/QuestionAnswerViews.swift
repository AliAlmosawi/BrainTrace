//
//  QuestionAnswerViews.swift
//  BrainTrace
//
//  How each question type is answered (while playing) and reviewed (feedback):
//  multiple choice, true or false, fill in the blank, pick all that apply, put in order.
//

import SwiftUI

let tournamentOptionLetters = ["A", "B", "C", "D", "E", "F"]

// MARK: - The player's answer before it is submitted

struct AnswerDraft {
    var choice: Int?
    var choices: Set<Int> = []
    var text = ""
    var order: [Int] = []

    init(for question: TournamentQuestion) {
        if question.kind == .ordering { order = question.shuffledOrder }
    }

    func isReady(for question: TournamentQuestion) -> Bool {
        switch question.kind {
        case .multipleChoice, .trueFalse: choice != nil
        case .multiSelect: !choices.isEmpty
        case .fillBlank: !text.trimmingCharacters(in: .whitespaces).isEmpty
        case .ordering: true
        }
    }

    /// What gets saved. When time runs out, whatever was picked so far still counts.
    func response(for question: TournamentQuestion) -> QuestionResponse {
        switch question.kind {
        case .multipleChoice, .trueFalse: QuestionResponse(choice: choice)
        case .multiSelect: QuestionResponse(choices: choices.isEmpty ? nil : choices.sorted())
        case .fillBlank: QuestionResponse(text: text.trimmingCharacters(in: .whitespaces).isEmpty ? nil : text)
        case .ordering: QuestionResponse(order: order)
        }
    }
}

// MARK: - Question text (the blank is drawn as a line)

struct TournamentQuestionText: View {
    let question: TournamentQuestion
    var size: CGFloat = 20

    var body: some View {
        Text(question.kind == .fillBlank
             ? question.text.replacingOccurrences(of: TournamentQuestion.blank, with: "______")
             : question.text)
            .btFont(size: size, weight: .semibold)
            .foregroundColor(.btInk)
            .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - Option row

enum TournamentOptionState { case normal, selected, correct, wrong, missed }

struct TournamentOptionRow: View {
    let marker: String          // a letter, or "" to show a tick box
    let text: String
    let state: TournamentOptionState
    var isCheckbox = false

    private var highlighted: Bool { state != .normal }
    private var accent: Color {
        switch state {
        case .wrong: .btDanger
        case .missed: .btWarm
        default: .btButtonGreen
        }
    }

    var body: some View {
        HStack(spacing: 12) {
            if isCheckbox {
                Image(systemName: state == .normal ? "square" : "checkmark.square.fill")
                    .btFont(size: 20)
                    .foregroundColor(state == .normal ? .btMuted : accent)
                    .frame(width: 26, height: 26)
            } else {
                Text(marker)
                    .btFont(size: 12, weight: .bold)
                    .foregroundColor(highlighted ? Color.btOnPrimary : .btTealText)
                    .frame(width: 26, height: 26)
                    .background(RoundedRectangle(cornerRadius: 7).fill(highlighted ? accent : Color.btMintFill))
            }

            Text(text)
                .btFont(size: 15)
                .foregroundColor(.btInk)
                .multilineTextAlignment(.leading)

            Spacer(minLength: 0)

            switch state {
            case .correct: Image(systemName: "checkmark.circle.fill").foregroundColor(.btButtonGreen)
            case .wrong: Image(systemName: "xmark.circle.fill").foregroundColor(accent)
            case .missed:
                Text("Missed").btFont(size: 11, weight: .semibold).foregroundColor(.btWarmText)
            default: EmptyView()
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color.btSurface))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(accent, lineWidth: highlighted ? 2 : 0))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(state == .selected ? .isSelected : [])
    }
}

// MARK: - Answering

struct AnswerInputView: View {
    let question: TournamentQuestion
    @Binding var draft: AnswerDraft
    var onSubmitText: () -> Void = {}

    @FocusState private var typing: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(question.kind.instruction, systemImage: question.kind.icon)
                .btFont(size: 12, weight: .medium)
                .foregroundColor(.btTealText)

            switch question.kind {
            case .multipleChoice: multipleChoice
            case .trueFalse: trueFalse
            case .multiSelect: multiSelect
            case .fillBlank: fillBlank
            case .ordering: ordering
            }
        }
    }

    private var multipleChoice: some View {
        ForEach(Array(question.options.enumerated()), id: \.offset) { index, option in
            Button { draft.choice = index } label: {
                TournamentOptionRow(marker: tournamentOptionLetters[min(index, 5)], text: option,
                                    state: draft.choice == index ? .selected : .normal)
            }
            .buttonStyle(.plain)
        }
    }

    private var trueFalse: some View {
        HStack(spacing: 12) {
            tfTile("True", icon: "checkmark", index: 0)
            tfTile("False", icon: "xmark", index: 1)
        }
    }

    private func tfTile(_ title: String, icon: String, index: Int) -> some View {
        let selected = draft.choice == index
        return Button { draft.choice = index } label: {
            VStack(spacing: 8) {
                Image(systemName: icon).btFont(size: 28, weight: .bold)
                Text(title).btFont(size: 17, weight: .semibold)
            }
            .foregroundColor(selected ? Color.btOnPrimary : .btTealText)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 26)
            .background(RoundedRectangle(cornerRadius: 18).fill(selected ? Color.btButtonGreen : Color.btSurface))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.btButtonGreen.opacity(0.4), lineWidth: selected ? 0 : 1))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var multiSelect: some View {
        ForEach(Array(question.options.enumerated()), id: \.offset) { index, option in
            Button {
                if draft.choices.contains(index) { draft.choices.remove(index) } else { draft.choices.insert(index) }
            } label: {
                TournamentOptionRow(marker: "", text: option,
                                    state: draft.choices.contains(index) ? .selected : .normal, isCheckbox: true)
            }
            .buttonStyle(.plain)
        }
    }

    private var fillBlank: some View {
        TextField("Your answer", text: $draft.text)
            .btFont(size: 18, weight: .medium)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .submitLabel(.done)
            .focused($typing)
            .onSubmit(onSubmitText)
            .padding(16)
            .background(RoundedRectangle(cornerRadius: 14).fill(Color.btSurface))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.btButtonGreen, lineWidth: typing ? 2 : 1))
            .onAppear { typing = true }
    }

    private var ordering: some View {
        ForEach(Array(draft.order.enumerated()), id: \.element) { position, item in
            HStack(spacing: 12) {
                Text("\(position + 1)")
                    .btFont(size: 12, weight: .bold)
                    .foregroundColor(.btTealText)
                    .frame(width: 26, height: 26)
                    .background(Circle().fill(Color.btMintFill))
                Text(question.options[item])
                    .btFont(size: 15)
                    .foregroundColor(.btInk)
                Spacer(minLength: 0)
                moveButton("chevron.up", disabled: position == 0) { move(position, by: -1) }
                moveButton("chevron.down", disabled: position == draft.order.count - 1) { move(position, by: 1) }
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 14).fill(Color.btSurface))
        }
    }

    private func move(_ position: Int, by delta: Int) {
        withAnimation(.snappy) { draft.order.swapAt(position, position + delta) }
    }

    private func moveButton(_ icon: String, disabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .btFont(size: 14, weight: .bold)
                .foregroundColor(.btTealText)
                .frame(width: 34, height: 34)
                .background(Circle().fill(Color.btMintFill))
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .opacity(disabled ? 0.3 : 1)
        .accessibilityLabel(icon == "chevron.up" ? "Move up" : "Move down")
    }
}

// MARK: - Feedback: the right answer next to yours

struct AnswerReviewView: View {
    let question: TournamentQuestion
    let response: QuestionResponse?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            switch question.kind {
            case .multipleChoice, .trueFalse:
                ForEach(Array(question.options.enumerated()), id: \.offset) { index, option in
                    TournamentOptionRow(marker: tournamentOptionLetters[min(index, 5)], text: option,
                                        state: index == question.correctIndex ? .correct
                                            : index == response?.choice ? .wrong : .normal)
                }
            case .multiSelect:
                let chosen = Set(response?.choices ?? [])
                ForEach(Array(question.options.enumerated()), id: \.offset) { index, option in
                    let right = question.correctIndices.contains(index)
                    TournamentOptionRow(marker: "", text: option,
                                        state: right ? (chosen.contains(index) ? .correct : .missed)
                                            : chosen.contains(index) ? .wrong : .normal,
                                        isCheckbox: true)
                }
            case .fillBlank:
                let typed = response?.text ?? ""
                TournamentOptionRow(marker: "", text: typed.isEmpty ? "No answer" : "You typed: \(typed)",
                                    state: question.isCorrect(response) ? .correct : .wrong)
                if !question.isCorrect(response) {
                    TournamentOptionRow(marker: "", text: "Answer: \(question.answerSummary)", state: .correct)
                }
            case .ordering:
                let order = response?.order ?? []
                Text("Correct order")
                    .btFont(size: 12, weight: .semibold)
                    .foregroundColor(.btMuted)
                ForEach(Array(question.options.enumerated()), id: \.offset) { index, item in
                    let placedRight = order.indices.contains(index) && order[index] == index
                    TournamentOptionRow(marker: "\(index + 1)", text: item, state: placedRight ? .correct : .wrong)
                }
            }
        }
    }
}
