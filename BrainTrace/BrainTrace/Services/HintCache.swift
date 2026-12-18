import Foundation

actor HintCache {
    static let shared = HintCache()

    private let storeKey = "hintCache.v1"
    private var store: [String: String]

    private init() {
        if let data = UserDefaults.standard.data(forKey: storeKey),
           let saved = try? JSONDecoder().decode([String: String].self, from: data) {
            store = saved
        } else {
            store = [:]
        }
    }

    func hint(for question: Question) -> String? {
        store[Self.key(for: question)]
    }

    func save(_ hint: String, for question: Question) {
        store[Self.key(for: question)] = hint
        if let data = try? JSONEncoder().encode(store) {
            UserDefaults.standard.set(data, forKey: storeKey)
        }
    }

    // Stable key: the question id changes on every launch, the text does not
    private static func key(for question: Question) -> String {
        question.text + "|" + question.options.joined(separator: "|")
    }
}
