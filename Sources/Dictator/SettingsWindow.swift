import AppKit
import AVFoundation
import ServiceManagement
import SwiftUI

struct SettingsView: View {
    @ObservedObject var appState: AppState
    var modelManager: ModelManager
    var onHotkeyChange: (HotkeyConfig) -> Void
    var onSelectModel: (String) -> Void

    var body: some View {
        TabView {
            GeneralTab(onHotkeyChange: onHotkeyChange)
                .tabItem { Label("Regime", systemImage: "building.columns") }
            ModelsTab(appState: appState, modelManager: modelManager, onSelectModel: onSelectModel)
                .tabItem { Label("Scribes", systemImage: "scroll") }
            DictionaryTab()
                .tabItem { Label("Censorship", systemImage: "character.book.closed") }
        }
        .frame(width: 520, height: 460)
        .tint(Palette.oxblood)
    }
}

// MARK: - General

private struct GeneralTab: View {
    var onHotkeyChange: (HotkeyConfig) -> Void

    @State private var hotkey = Settings.hotkey
    @State private var isRecording = false
    @State private var monitor: Any?
    @State private var heldKeys: [HotkeyKey] = []
    @State private var language = Settings.language
    @State private var aiCleanup = Settings.aiCleanup
    @State private var soundFeedback = Settings.soundFeedback
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var axGranted = AXIsProcessTrusted()
    @State private var micGranted = AVCaptureDevice.authorizationStatus(for: .audio) == .authorized

    private let refresh = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        Form {
            Section(header: BannerHeader(title: "Chain of Command (shortcut)")) {
                HStack {
                    Text(recorderText)
                        .font(.system(.body, design: .monospaced))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .frame(minWidth: 110)
                        .background(
                            RoundedRectangle(cornerRadius: 6)
                                .fill(isRecording ? Palette.oxblood.opacity(0.15) : Color.primary.opacity(0.06))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 6)
                                .strokeBorder(isRecording ? Palette.oxblood : Color.primary.opacity(0.15))
                        )
                    Button(isRecording ? "Cancel" : "Reassign…") {
                        isRecording ? stopRecording() : startRecording()
                    }
                }
                Text(isRecording
                     ? "Hold the key — or any keys together — that shall summon the regime; saved when you let go. Esc cancels."
                     : "Hold to address the nation, release to enact. Double-tap for hands-free rule; tap again to stop. Esc cancels.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section(header: BannerHeader(title: "Affairs of State")) {
                Picker("Official state language", selection: $language) {
                    ForEach(Language.allCases, id: \.self) { Text($0.label).tag($0) }
                }
                .onChange(of: language) { _, newValue in Settings.language = newValue }

                if AICleanup.isAvailable {
                    Toggle("Ministry of Truth — AI cleanup (on-device)", isOn: $aiCleanup)
                        .onChange(of: aiCleanup) { _, newValue in Settings.aiCleanup = newValue }
                } else {
                    Toggle("Ministry of Truth — AI cleanup (on-device)", isOn: .constant(false))
                        .disabled(true)
                    Text("The Ministry is closed — enable Apple Intelligence in System Settings.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Toggle("Ceremonial fanfare (sound feedback)", isOn: $soundFeedback)
                    .onChange(of: soundFeedback) { _, newValue in Settings.soundFeedback = newValue }

                Toggle("Eternal rule (launch at login)", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, newValue in
                        do {
                            if newValue {
                                try SMAppService.mainApp.register()
                            } else {
                                try SMAppService.mainApp.unregister()
                            }
                        } catch {
                            launchAtLogin = SMAppService.mainApp.status == .enabled
                        }
                    }
            }

            Section(header: BannerHeader(title: "Instruments of Power")) {
                PermissionRow(
                    name: "Accessibility",
                    granted: axGranted,
                    detail: "Absolute power — required for the global shortcut and pasting.",
                    pane: "Privacy_Accessibility"
                )
                PermissionRow(
                    name: "Microphone",
                    granted: micGranted,
                    detail: "To hear your every word.",
                    pane: "Privacy_Microphone"
                )
            }
        }
        .formStyle(.grouped)
        .onReceive(refresh) { _ in
            axGranted = AXIsProcessTrusted()
            micGranted = AVCaptureDevice.authorizationStatus(for: .audio) == .authorized
        }
        .onDisappear { stopRecording() }
    }

    // MARK: Shortcut recording

    private var recorderText: String {
        guard isRecording else { return hotkey.label }
        guard !heldKeys.isEmpty else { return "Awaiting orders…" }
        return heldKeys.map(\.label).joined(separator: " ") + "…"
    }

    private func startRecording() {
        isRecording = true
        heldKeys = []
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp, .flagsChanged]) { event in
            handleCapture(event)
            return nil
        }
    }

    private func stopRecording() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        isRecording = false
        heldKeys = []
    }

    /// Chord capture: every key pressed joins the chord; the first release
    /// commits whatever is held at that moment.
    private func handleCapture(_ event: NSEvent) {
        let keyCode = Int64(event.keyCode)
        switch event.type {
        case .flagsChanged:
            guard let flag = HotkeyConfig.modifierFlag(for: keyCode),
                  let label = HotkeyConfig.modifierLabel(for: keyCode) else { return }
            let cgFlags = CGEventFlags(rawValue: UInt64(event.modifierFlags.rawValue))
            if cgFlags.contains(flag) {
                keyPressed(HotkeyKey(keyCode: keyCode, isModifier: true, label: label))
            } else {
                keyReleased(keyCode)
            }
        case .keyDown:
            if event.isARepeat { return }
            if keyCode == 53 { // esc cancels
                stopRecording()
                return
            }
            keyPressed(HotkeyKey(keyCode: keyCode, isModifier: false, label: Self.keyLabel(for: event)))
        case .keyUp:
            keyReleased(keyCode)
        default:
            break
        }
    }

    private func keyPressed(_ key: HotkeyKey) {
        guard !heldKeys.contains(where: { $0.keyCode == key.keyCode }) else { return }
        heldKeys.append(key)
    }

    private func keyReleased(_ keyCode: Int64) {
        guard heldKeys.contains(where: { $0.keyCode == keyCode }) else { return }
        apply(HotkeyConfig(keys: heldKeys))
    }

    private func apply(_ config: HotkeyConfig) {
        stopRecording()
        hotkey = config
        Settings.hotkey = config
        onHotkeyChange(config)
    }

    private static func keyLabel(for event: NSEvent) -> String {
        let names: [Int64: String] = [
            122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6",
            98: "F7", 100: "F8", 101: "F9", 109: "F10", 103: "F11", 111: "F12",
            105: "F13", 107: "F14", 113: "F15", 106: "F16", 64: "F17", 79: "F18",
            80: "F19", 90: "F20",
            49: "Space", 36: "Return", 48: "Tab", 51: "Delete", 117: "⌦",
            115: "Home", 119: "End", 116: "Page Up", 121: "Page Down",
            123: "←", 124: "→", 125: "↓", 126: "↑",
        ]
        if let name = names[Int64(event.keyCode)] { return name }
        if let chars = event.charactersIgnoringModifiers, !chars.isEmpty,
           let scalar = chars.unicodeScalars.first, scalar.value >= 0x20, scalar.value < 0xF700 {
            return chars.uppercased()
        }
        return "Key \(event.keyCode)"
    }
}

struct PermissionRow: View {
    let name: String
    let granted: Bool
    let detail: String
    let pane: String

    var body: some View {
        HStack {
            Image(systemName: granted ? "checkmark.circle.fill" : "xmark.circle.fill")
                .foregroundStyle(granted ? Palette.gold : Palette.oxbloodBright)
            VStack(alignment: .leading) {
                Text(name)
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if !granted {
                Button("Petition macOS…") {
                    let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane)")!
                    NSWorkspace.shared.open(url)
                }
            }
        }
    }
}

// MARK: - Models

private struct ModelsTab: View {
    @ObservedObject var appState: AppState
    var modelManager: ModelManager
    var onSelectModel: (String) -> Void

    @State private var selectedID = Settings.modelID

    var body: some View {
        Form {
            Section(header: BannerHeader(title: "Court Scribes (Whisper models)")) {
                ForEach(WhisperModel.all, id: \.id) { model in
                    modelRow(model)
                }
            }
            Section {
                Text("Scribes are housed in ~/Library/Application Support/Dictator/models. Appointing a scribe who hasn't been recruited starts the download.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }

    private func modelRow(_ model: WhisperModel) -> some View {
        let isActive = model.id == selectedID
        let downloaded = modelManager.isDownloaded(model)

        return HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(model.label)
                if isActive {
                    statusLine
                } else {
                    Text(downloaded ? "Awaiting orders" : "Not yet recruited")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            if isActive {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(Palette.gold)
            } else {
                Button(downloaded ? "Appoint" : "Recruit & Appoint") {
                    selectedID = model.id
                    onSelectModel(model.id)
                }
                if downloaded {
                    Button(role: .destructive) {
                        try? FileManager.default.removeItem(at: modelManager.localURL(for: model))
                        // Poke the shared state so the row re-renders.
                        appState.objectWillChange.send()
                    } label: {
                        Image(systemName: "trash")
                    }
                    .help("Execute (delete the model)")
                }
            }
        }
        .padding(.vertical, 2)
    }

    @ViewBuilder
    private var statusLine: some View {
        switch appState.modelPhase {
        case .missing:
            Text("Not yet recruited").font(.caption).foregroundStyle(.secondary)
        case .downloading(let progress):
            ProgressView(value: progress)
                .frame(maxWidth: 180)
            Text("Recruiting… \(Int(progress * 100))%")
                .font(.caption)
                .foregroundStyle(.secondary)
        case .loading:
            Text("Reporting for duty…").font(.caption).foregroundStyle(.secondary)
        case .ready:
            Text("In service").font(.caption).foregroundStyle(Palette.gold)
        case .failed:
            Text("Defected (failed to load)").font(.caption).foregroundStyle(Palette.oxbloodBright)
        }
    }
}

// MARK: - Dictionary

private struct DictionaryTab: View {
    @State private var content = ""
    @State private var savedContent = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("The regime decides how words are written. One replacement per line: spoken form = written form. Matching is case-insensitive, whole words. Lines starting with # are ignored.")
                .font(.caption)
                .foregroundStyle(.secondary)

            TextEditor(text: $content)
                .font(.system(.body, design: .monospaced))
                .scrollContentBackground(.hidden)
                .padding(6)
                .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color.primary.opacity(0.12)))

            HStack {
                Text("Enforced on every decree, before the Ministry of Truth.")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                Spacer()
                Button("Enact") { save() }
                    .keyboardShortcut("s")
                    .disabled(content == savedContent)
            }
        }
        .padding(16)
        .onAppear { load() }
        .onDisappear { save() }
    }

    private func load() {
        TextCleaner.ensureDictionaryExists()
        content = (try? String(contentsOf: TextCleaner.dictionaryURL, encoding: .utf8)) ?? ""
        savedContent = content
    }

    private func save() {
        guard content != savedContent else { return }
        try? content.write(to: TextCleaner.dictionaryURL, atomically: true, encoding: .utf8)
        savedContent = content
    }
}

// MARK: - Window

final class SettingsWindowController {
    private var window: NSWindow?

    func show(appState: AppState,
              modelManager: ModelManager,
              onHotkeyChange: @escaping (HotkeyConfig) -> Void,
              onSelectModel: @escaping (String) -> Void) {
        if window == nil {
            let view = SettingsView(appState: appState,
                                    modelManager: modelManager,
                                    onHotkeyChange: onHotkeyChange,
                                    onSelectModel: onSelectModel)
            let window = NSWindow(
                contentRect: .zero,
                styleMask: [.titled, .closable],
                backing: .buffered,
                defer: false
            )
            window.title = "Ministry of Settings"
            window.contentView = NSHostingView(rootView: view)
            window.isReleasedWhenClosed = false
            window.setContentSize(window.contentView!.fittingSize)
            window.center()
            self.window = window
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }
}
