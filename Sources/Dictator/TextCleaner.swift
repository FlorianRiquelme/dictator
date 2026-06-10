import Foundation

enum TextCleaner {
    static var dictionaryURL: URL {
        Settings.supportDirectory.appendingPathComponent("dictionary.txt")
    }

    static func ensureDictionaryExists() {
        let url = dictionaryURL
        guard !FileManager.default.fileExists(atPath: url.path) else { return }
        let template = """
        # Dictator personal dictionary
        # One replacement per line: spoken form = written form
        # Lines starting with # are ignored. Matching is case-insensitive, whole words.
        #
        # Examples:
        # devops = DevOps
        # jira = Jira
        """
        try? template.write(to: url, atomically: true, encoding: .utf8)
    }

    /// Written forms from the dictionary, fed to whisper as the initial prompt
    /// so names and jargon are recognized correctly in the first place instead
    /// of being patched after the fact.
    static func vocabularyPrompt() -> String? {
        let words = loadDictionary().map(\.1)
        guard !words.isEmpty else { return nil }
        return words.joined(separator: ", ")
    }

    static func clean(_ raw: String) -> String {
        var text = raw

        // Conservative filler removal. Deliberately excludes "um" and "er",
        // which are real German/English words.
        let fillers = "(?i)(?<=^|[\\s,.])(?:uh+m*|ähm+|äh+|hmm+|mhm+)(?=$|[\\s,.!?])"
        text = text.replacingOccurrences(of: fillers, with: "", options: .regularExpression)

        for (from, to) in loadDictionary() {
            let escaped = NSRegularExpression.escapedPattern(for: from)
            text = text.replacingOccurrences(of: "(?i)\\b\(escaped)\\b",
                                             with: to,
                                             options: .regularExpression)
        }

        text = text.replacingOccurrences(of: "\\s+([,.!?;:])", with: "$1", options: .regularExpression)
        text = text.replacingOccurrences(of: " {2,}", with: " ", options: .regularExpression)
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func loadDictionary() -> [(String, String)] {
        guard let content = try? String(contentsOf: dictionaryURL, encoding: .utf8) else { return [] }
        return content.split(separator: "\n").compactMap { line in
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty, !trimmed.hasPrefix("#") else { return nil }
            let parts = trimmed.split(separator: "=", maxSplits: 1)
            guard parts.count == 2 else { return nil }
            let from = parts[0].trimmingCharacters(in: .whitespaces)
            let to = parts[1].trimmingCharacters(in: .whitespaces)
            guard !from.isEmpty, !to.isEmpty else { return nil }
            return (from, to)
        }
    }
}
