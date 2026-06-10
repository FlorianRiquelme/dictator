import Foundation

final class History: ObservableObject {
    struct Item: Codable, Identifiable {
        let text: String
        let date: Date
        // Optional so items persisted by older builds keep decoding.
        var raw: String?
        var duration: TimeInterval?

        var id: Date { date }
        var wordCount: Int { History.wordCount(of: text) }
    }

    @Published private(set) var items: [Item] = []
    private let maxItems = 50

    private var fileURL: URL {
        Settings.supportDirectory.appendingPathComponent("history.json")
    }

    init() {
        if let data = try? Data(contentsOf: fileURL),
           let decoded = try? JSONDecoder().decode([Item].self, from: data) {
            items = decoded
        }
    }

    func add(_ text: String, raw: String? = nil, duration: TimeInterval? = nil) {
        items.insert(Item(text: text, date: Date(), raw: raw, duration: duration), at: 0)
        if items.count > maxItems {
            items.removeLast(items.count - maxItems)
        }
        save()

        Settings.statsTotalWords += Self.wordCount(of: text)
        Settings.statsTotalSeconds += duration ?? 0
        Settings.statsTotalCount += 1
    }

    func clear() {
        items.removeAll()
        save()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(items) {
            try? data.write(to: fileURL)
        }
    }

    static func wordCount(of text: String) -> Int {
        text.split(whereSeparator: \.isWhitespace).count
    }

    // MARK: - Stats

    struct Stats {
        let wordsToday: Int
        let wordsTotal: Int
        let averageWPM: Double?
        let secondsSaved: Double
    }

    /// Typing speed used to estimate time saved by speaking instead.
    private static let typingWPM: Double = 40

    func stats() -> Stats {
        let calendar = Calendar.current
        let wordsToday = items
            .filter { calendar.isDateInToday($0.date) }
            .reduce(0) { $0 + $1.wordCount }

        let totalWords = Settings.statsTotalWords
        let totalSeconds = Settings.statsTotalSeconds
        let wpm: Double? = totalSeconds > 5 ? Double(totalWords) / (totalSeconds / 60) : nil

        // Time it would have taken to type all dictated words, minus speaking time.
        let typingSeconds = Double(totalWords) / Self.typingWPM * 60
        let saved = max(0, typingSeconds - totalSeconds)

        return Stats(wordsToday: wordsToday,
                     wordsTotal: totalWords,
                     averageWPM: wpm,
                     secondsSaved: saved)
    }
}
