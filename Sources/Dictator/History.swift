import Foundation

final class History {
    struct Item: Codable {
        let text: String
        let date: Date
    }

    private(set) var items: [Item] = []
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

    func add(_ text: String) {
        items.insert(Item(text: text, date: Date()), at: 0)
        if items.count > maxItems {
            items.removeLast(items.count - maxItems)
        }
        if let data = try? JSONEncoder().encode(items) {
            try? data.write(to: fileURL)
        }
    }
}
