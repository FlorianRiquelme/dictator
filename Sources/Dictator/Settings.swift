import Foundation
import CoreGraphics

/// One physical key in a dictation chord. Modifier-style keys (fn, ⌘, ⌥, …) are
/// tracked via flagsChanged events; any other key via keyDown/keyUp.
struct HotkeyKey: Codable, Equatable {
    var keyCode: Int64
    var isModifier: Bool
    var label: String

    var flag: CGEventFlags? { HotkeyConfig.modifierFlag(for: keyCode) }
}

/// A user-recorded dictation shortcut: a single key or any chord of keys held
/// together (fn, ⌥ Space, ⌘ ⌥, two letter keys, …).
struct HotkeyConfig: Equatable {
    var keys: [HotkeyKey]

    var label: String { keys.map(\.label).joined(separator: " ") }

    static let fn = HotkeyConfig(keys: [HotkeyKey(keyCode: 63, isModifier: true, label: "fn")])

    static func modifierFlag(for keyCode: Int64) -> CGEventFlags? {
        switch keyCode {
        case 63: return .maskSecondaryFn
        case 54, 55: return .maskCommand
        case 58, 61: return .maskAlternate
        case 56, 60: return .maskShift
        case 59, 62: return .maskControl
        case 57: return .maskAlphaShift
        default: return nil
        }
    }

    static func modifierLabel(for keyCode: Int64) -> String? {
        switch keyCode {
        case 63: return "fn"
        case 55: return "⌘"
        case 54: return "right ⌘"
        case 58: return "⌥"
        case 61: return "right ⌥"
        case 56: return "⇧"
        case 60: return "right ⇧"
        case 59: return "⌃"
        case 62: return "right ⌃"
        case 57: return "⇪"
        default: return nil
        }
    }
}

extension HotkeyConfig: Codable {
    private enum CodingKeys: String, CodingKey { case keys, keyCode, isModifier, label, modifiers }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        if let keys = try container.decodeIfPresent([HotkeyKey].self, forKey: .keys) {
            self.keys = keys
            return
        }
        // Legacy formats: a single key, briefly also with combo modifier flags.
        let keyCode = try container.decode(Int64.self, forKey: .keyCode)
        let isModifier = try container.decode(Bool.self, forKey: .isModifier)
        let label = try container.decode(String.self, forKey: .label)
        let flags = CGEventFlags(rawValue: try container.decodeIfPresent(UInt64.self, forKey: .modifiers) ?? 0)
        var keys: [HotkeyKey] = []
        for code: Int64 in [59, 58, 56, 55] where flags.contains(Self.modifierFlag(for: code)!) {
            keys.append(HotkeyKey(keyCode: code, isModifier: true, label: Self.modifierLabel(for: code)!))
        }
        let keyLabel = flags.isEmpty ? label : String(label.drop(while: { "⌃⌥⇧⌘".contains($0) }))
        keys.append(HotkeyKey(keyCode: keyCode, isModifier: isModifier, label: keyLabel))
        self.keys = keys
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(keys, forKey: .keys)
    }
}

enum Language: String, CaseIterable {
    case auto, en, de

    var label: String {
        switch self {
        case .auto: return "Auto-detect"
        case .en: return "English"
        case .de: return "German"
        }
    }
}

enum Settings {
    private static let defaults = UserDefaults.standard

    static var hotkey: HotkeyConfig {
        get {
            if let data = defaults.data(forKey: "hotkeyConfig"),
               let config = try? JSONDecoder().decode(HotkeyConfig.self, from: data) {
                return config
            }
            // Migrate the old preset-based setting.
            switch defaults.string(forKey: "hotkey") {
            case "rightCommand": return HotkeyConfig(keys: [HotkeyKey(keyCode: 54, isModifier: true, label: "right ⌘")])
            case "rightOption": return HotkeyConfig(keys: [HotkeyKey(keyCode: 61, isModifier: true, label: "right ⌥")])
            default: return .fn
            }
        }
        set {
            if let data = try? JSONEncoder().encode(newValue) {
                defaults.set(data, forKey: "hotkeyConfig")
            }
        }
    }

    static var language: Language {
        get { Language(rawValue: defaults.string(forKey: "language") ?? "") ?? .auto }
        set { defaults.set(newValue.rawValue, forKey: "language") }
    }

    static var modelID: String {
        get { defaults.string(forKey: "modelID") ?? WhisperModel.defaultModel.id }
        set { defaults.set(newValue, forKey: "modelID") }
    }

    static var aiCleanup: Bool {
        get { defaults.object(forKey: "aiCleanup") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "aiCleanup") }
    }

    static var soundFeedback: Bool {
        get { defaults.object(forKey: "soundFeedback") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "soundFeedback") }
    }

    static var onboardingDone: Bool {
        get { defaults.bool(forKey: "onboardingDone") }
        set { defaults.set(newValue, forKey: "onboardingDone") }
    }

    // All-time dictation stats (history itself only keeps the last 50 items).
    static var statsTotalWords: Int {
        get { defaults.integer(forKey: "statsTotalWords") }
        set { defaults.set(newValue, forKey: "statsTotalWords") }
    }

    static var statsTotalSeconds: Double {
        get { defaults.double(forKey: "statsTotalSeconds") }
        set { defaults.set(newValue, forKey: "statsTotalSeconds") }
    }

    static var statsTotalCount: Int {
        get { defaults.integer(forKey: "statsTotalCount") }
        set { defaults.set(newValue, forKey: "statsTotalCount") }
    }

    /// First day of the regime ("Day N" in the State of the Nation address).
    /// Set on first access, so existing installs start counting from now.
    static var regimeFounded: Date {
        if let date = defaults.object(forKey: "regimeFounded") as? Date { return date }
        let now = Date()
        defaults.set(now, forKey: "regimeFounded")
        return now
    }

    static var supportDirectory: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Dictator", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }
}
