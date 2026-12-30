import Foundation

struct CoachPlan {
    let focusTitle: String
    let revisitText: String
    let ruleTitle: String
    let ruleText: String
    let missedNumbers: [Int]
    let reviewTitle: String?
    let guidedCount: Int
}

enum CoachPlanner {
    private struct Tip {
        let focus: String
        let ruleTitle: String
        let ruleText: String
    }

    // One tip for each skill used in QuestionBank
    private static let tips: [String: Tip] = [
        "Avoid reversed conclusions": Tip(
            focus: "Don’t reverse the rule.",
            ruleTitle: "“If A, then B” is not “if B, then A.”",
            ruleText: "An alert can have more than one cause. Seeing an alert does not prove that a sensor failed."),
        "Apply a general rule": Tip(
            focus: "Start from the rule.",
            ruleTitle: "“All A are B” covers every A.",
            ruleText: "If something belongs to the group, it gets what the whole group has. Start with the group, then check the example."),
        "Use the contrapositive": Tip(
            focus: "Work backwards.",
            ruleTitle: "“If A, then B” also means “no B, so no A.”",
            ruleText: "If the result did not happen, the cause cannot have happened either."),
        "Eliminate the impossible": Tip(
            focus: "Cross out what is ruled out.",
            ruleTitle: "“Either A or B” plus “not A” gives B.",
            ruleText: "When one of two options must be true and one is ruled out, the other is left."),
        "Read quantifiers carefully": Tip(
            focus: "Watch “some” and “all”.",
            ruleTitle: "“Some” does not tell you which ones.",
            ruleText: "“All” covers every member. “Some” only promises at least one, so do not stretch it to a group it never names."),
        "Follow the chain": Tip(
            focus: "Follow the chain.",
            ruleTitle: "Each step needs the one before it.",
            ruleText: "In “if A then B, if B then C”, a missing C breaks the chain from the start. Walk backwards one link at a time.")
    ]

    private static let fallback = Tip(
        focus: "Keep your reasoning sharp.",
        ruleTitle: "Start with the rule, then check the example.",
        ruleText: "Ask what the facts guarantee, not what they only suggest.")

    static func plan(from missed: [MissedQuestion]) -> CoachPlan {
        let numbers = Array(Set(missed.map { $0.number })).sorted()

        // The skill the player missed most often decides the focus
        var counts: [String: Int] = [:]
        for item in missed {
            if let skill = item.question.skill { counts[skill, default: 0] += 1 }
        }
        let topSkill = counts
            .sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }
            .first?.key
        let tip = topSkill.flatMap { tips[$0] } ?? generatedTip(for: topSkill, in: missed)

        let revisit: String
        let review: String?
        switch numbers.count {
        case 0:
            revisit = "Play a practice match and your coach will find your next step."
            review = nil
        case 1:
            revisit = "Revisit question \(numbers[0]) from your last match."
            review = "Review question \(numbers[0])"
        default:
            revisit = "Revisit questions \(list(numbers, last: "and")) from your last match."
            review = "Review questions \(list(numbers, last: "&"))"
        }

        return CoachPlan(focusTitle: tip.focus,
                         revisitText: revisit,
                         ruleTitle: tip.ruleTitle,
                         ruleText: tip.ruleText,
                         missedNumbers: numbers,
                         reviewTitle: review,
                         guidedCount: 5)   // a practice round is 5 questions (Feature 7)
    }
    /// Skills without a ready-made tip (Science, History, Tech, some Logic) get a plan
    /// built from the question the player actually missed.
    private static func generatedTip(for skill: String?, in missed: [MissedQuestion]) -> Tip {
        let item = missed.first { $0.question.skill == skill } ?? missed.first
        guard let question = item?.question else { return fallback }

        let correct = question.options.indices.contains(question.correctIndex)
            ? question.options[question.correctIndex] : ""
        let explanation = question.explanation.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !explanation.isEmpty else { return fallback }

        let focus = skill.map { "Revisit \($0.lowercased())." } ?? "Review what you missed."
        let title = correct.isEmpty ? "Here is the key idea." : "Why “\(correct)” is right."
        return Tip(focus: focus, ruleTitle: title, ruleText: explanation)
    }
    private static func list(_ numbers: [Int], last: String) -> String {
        let parts = numbers.map(String.init)
        guard parts.count > 1 else { return parts.first ?? "" }
        return parts.dropLast().joined(separator: ", ") + " \(last) " + parts[parts.count - 1]
    }
}
