import Foundation
import CoreGraphics

/// A user-recorded dictation key. Modifier-style keys (fn, ⌘, ⌥, …) are tracked
/// via flagsChanged events; any other key via keyDown/keyUp.
struct HotkeyConfig: Codable, Equatable {
    var keyCode: Int64
    var isModifier: Bool
    var label: String

    static let fn = HotkeyConfig(keyCode: 63, isModifier: true, label: "fn")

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

    var flag: CGEventFlags? { Self.modifierFlag(for: keyCode) }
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
            case "rightCommand": return HotkeyConfig(keyCode: 54, isModifier: true, label: "right ⌘")
            case "rightOption": return HotkeyConfig(keyCode: 61, isModifier: true, label: "right ⌥")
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

    static var supportDirectory: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Dictator", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }
}
