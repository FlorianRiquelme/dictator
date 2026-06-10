import AppKit
import AVFoundation
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate {
    private enum State {
        case idle
        case recording
        case processing
    }

    private enum ModelState {
        case missing
        case downloading(Double)
        case loading
        case ready
        case failed
    }

    private var statusItem: NSStatusItem!
    private let hotkeyListener = HotkeyListener()
    private let recorder = AudioRecorder()
    private let transcriber = Transcriber()
    private let modelManager = ModelManager()
    private let indicator = Indicator()
    private let history = History()
    private let settingsWindow = SettingsWindowController()

    private var state: State = .idle
    private var modelState: ModelState = .missing

    // Tap detection for Wispr-style hands-free mode:
    // hold = push-to-talk; double-tap = lock recording until the next tap.
    private var keyDownTime: Date?
    private var lastTapTime: Date?
    private var isLocked = false
    private var pendingDiscard: DispatchWorkItem?
    private let tapMaxDuration: TimeInterval = 0.35
    private let doubleTapWindow: TimeInterval = 0.4

    func applicationDidFinishLaunching(_ notification: Notification) {
        Transcriber.silenceLogs()
        TextCleaner.ensureDictionaryExists()

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        updateStatusIcon()
        rebuildMenu()

        recorder.levelHandler = { [weak self] level in
            DispatchQueue.main.async { self?.indicator.setLevel(level) }
        }
        hotkeyListener.onDown = { [weak self] in self?.hotkeyDown() }
        hotkeyListener.onUp = { [weak self] in self?.hotkeyUp() }

        modelManager.onProgress = { [weak self] progress in
            self?.modelState = .downloading(progress)
            self?.rebuildMenu()
        }
        modelManager.onFinished = { [weak self] url in
            guard let self else { return }
            if let url {
                self.loadModel(at: url)
            } else {
                self.modelState = .failed
                self.rebuildMenu()
            }
        }

        requestPermissions()
        startHotkeyListener()
        prepareModel()
    }

    // MARK: - Setup

    private func requestPermissions() {
        AVCaptureDevice.requestAccess(for: .audio) { _ in }
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        AXIsProcessTrustedWithOptions(options)
    }

    private func startHotkeyListener() {
        if !hotkeyListener.start() {
            // No Accessibility permission yet; retry until granted.
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
                self?.startHotkeyListener()
            }
        }
    }

    private func prepareModel() {
        let model = WhisperModel.byID(Settings.modelID)
        if modelManager.isDownloaded(model) {
            loadModel(at: modelManager.localURL(for: model))
        } else {
            modelState = .downloading(0)
            rebuildMenu()
            modelManager.download(model)
        }
    }

    private func loadModel(at url: URL) {
        modelState = .loading
        rebuildMenu()
        transcriber.load(modelPath: url.path) { [weak self] success in
            self?.modelState = success ? .ready : .failed
            self?.rebuildMenu()
        }
    }

    // MARK: - Dictation flow

    private func hotkeyDown() {
        if state == .recording {
            if isLocked {
                // Tap while locked stops the recording.
                stopAndProcess()
            } else if let last = lastTapTime, Date().timeIntervalSince(last) < doubleTapWindow {
                // Second tap of a double-tap: lock the mic open.
                pendingDiscard?.cancel()
                pendingDiscard = nil
                isLocked = true
                indicator.lock(stopHint: hotkeyListener.config.label)
            }
            return
        }

        guard state == .idle, case .ready = modelState else { return }
        do {
            try recorder.start()
            state = .recording
            keyDownTime = Date()
            indicator.show(.recording)
            updateStatusIcon()
        } catch {
            NSSound.beep()
        }
    }

    private func hotkeyUp() {
        guard state == .recording, !isLocked else { return }

        let duration = keyDownTime.map { Date().timeIntervalSince($0) } ?? 0
        if duration < tapMaxDuration {
            // A quick tap: keep the mic open briefly in case a second tap
            // arrives (double-tap = hands-free); otherwise discard.
            lastTapTime = Date()
            let work = DispatchWorkItem { [weak self] in self?.cancelRecording() }
            pendingDiscard = work
            DispatchQueue.main.asyncAfter(deadline: .now() + doubleTapWindow, execute: work)
        } else {
            stopAndProcess()
        }
    }

    private func cancelRecording() {
        guard state == .recording else { return }
        _ = recorder.stop()
        pendingDiscard = nil
        state = .idle
        indicator.hide()
        updateStatusIcon()
    }

    private func stopAndProcess() {
        guard state == .recording else { return }
        let samples = recorder.stop()
        pendingDiscard?.cancel()
        pendingDiscard = nil
        isLocked = false
        lastTapTime = nil

        // Ignore accidental taps shorter than half a second.
        guard samples.count > Int(AudioRecorder.sampleRate / 2) else {
            state = .idle
            indicator.hide()
            updateStatusIcon()
            return
        }

        state = .processing
        indicator.show(.processing)
        updateStatusIcon()

        transcriber.transcribe(samples: samples, language: Settings.language) { [weak self] text in
            guard let self else { return }
            let cleaned = TextCleaner.clean(text ?? "")
            guard !cleaned.isEmpty else {
                self.finish(nil)
                return
            }
            if Settings.aiCleanup && AICleanup.isAvailable {
                Task {
                    let polished = await AICleanup.clean(cleaned)
                    await MainActor.run { self.finish(polished) }
                }
            } else {
                self.finish(cleaned)
            }
        }
    }

    private func finish(_ text: String?) {
        state = .idle
        indicator.hide()
        updateStatusIcon()
        guard let text, !text.isEmpty else { return }
        Paster.paste(text)
        history.add(text)
        rebuildMenu()
    }

    // MARK: - Status item & menu

    private func updateStatusIcon() {
        let symbol: String
        switch state {
        case .idle: symbol = "mic"
        case .recording: symbol = "waveform"
        case .processing: symbol = "ellipsis.circle"
        }
        let image = NSImage(systemSymbolName: symbol, accessibilityDescription: "Dictator")
        image?.isTemplate = true
        statusItem.button?.image = image
    }

    private func rebuildMenu() {
        let menu = NSMenu()

        menu.addItem(disabledItem(statusLine()))
        menu.addItem(disabledItem("Hold \(hotkeyListener.config.label) and speak — or double-tap for hands-free"))
        menu.addItem(.separator())

        if !AXIsProcessTrusted() {
            let item = NSMenuItem(title: "⚠️ Grant Accessibility permission…",
                                  action: #selector(openAccessibilitySettings), keyEquivalent: "")
            item.target = self
            menu.addItem(item)
            menu.addItem(.separator())
        }

        if case .failed = modelState {
            let item = NSMenuItem(title: "⚠️ Model failed — retry download",
                                  action: #selector(retryModel), keyEquivalent: "")
            item.target = self
            menu.addItem(item)
            menu.addItem(.separator())
        }

        // Recent dictations
        if !history.items.isEmpty {
            let recentMenu = NSMenu()
            for item in history.items.prefix(10) {
                let title = item.text.count > 60 ? String(item.text.prefix(60)) + "…" : item.text
                let menuItem = NSMenuItem(title: title, action: #selector(copyHistoryItem(_:)), keyEquivalent: "")
                menuItem.target = self
                menuItem.representedObject = item.text
                recentMenu.addItem(menuItem)
            }
            let recentItem = NSMenuItem(title: "Recent Dictations", action: nil, keyEquivalent: "")
            recentItem.submenu = recentMenu
            menu.addItem(recentItem)
            menu.addItem(.separator())
        }

        let settingsItem = NSMenuItem(title: "Settings…", action: #selector(openSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)

        // Language
        let languageMenu = NSMenu()
        for language in Language.allCases {
            let item = NSMenuItem(title: language.label, action: #selector(selectLanguage(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = language.rawValue
            item.state = Settings.language == language ? .on : .off
            languageMenu.addItem(item)
        }
        let languageItem = NSMenuItem(title: "Language", action: nil, keyEquivalent: "")
        languageItem.submenu = languageMenu
        menu.addItem(languageItem)

        // Model
        let modelMenu = NSMenu()
        for model in WhisperModel.all {
            var title = model.label
            if !modelManager.isDownloaded(model) {
                title += "  (not downloaded)"
            }
            let item = NSMenuItem(title: title, action: #selector(selectModel(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = model.id
            item.state = Settings.modelID == model.id ? .on : .off
            modelMenu.addItem(item)
        }
        let modelItem = NSMenuItem(title: "Model", action: nil, keyEquivalent: "")
        modelItem.submenu = modelMenu
        menu.addItem(modelItem)

        // AI cleanup
        let aiItem = NSMenuItem(title: "AI Cleanup (on-device)", action: #selector(toggleAICleanup), keyEquivalent: "")
        aiItem.target = self
        if AICleanup.isAvailable {
            aiItem.state = Settings.aiCleanup ? .on : .off
        } else {
            aiItem.action = nil
            aiItem.title = "AI Cleanup (unavailable — enable Apple Intelligence)"
        }
        menu.addItem(aiItem)

        let dictionaryItem = NSMenuItem(title: "Edit Dictionary…", action: #selector(openDictionary), keyEquivalent: "")
        dictionaryItem.target = self
        menu.addItem(dictionaryItem)

        menu.addItem(.separator())

        let loginItem = NSMenuItem(title: "Launch at Login", action: #selector(toggleLaunchAtLogin), keyEquivalent: "")
        loginItem.target = self
        loginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(loginItem)

        let quitItem = NSMenuItem(title: "Quit Dictator", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        menu.addItem(quitItem)

        statusItem.menu = menu
    }

    private func statusLine() -> String {
        switch modelState {
        case .missing: return "Model not downloaded"
        case .downloading(let progress): return "Downloading model… \(Int(progress * 100))%"
        case .loading: return "Loading model…"
        case .ready: return "Ready"
        case .failed: return "Model failed to load"
        }
    }

    private func disabledItem(_ title: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.isEnabled = false
        return item
    }

    // MARK: - Actions

    @objc private func openSettings() {
        settingsWindow.show { [weak self] config in
            self?.hotkeyListener.config = config
            self?.rebuildMenu()
        }
    }

    @objc private func selectLanguage(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let language = Language(rawValue: raw) else { return }
        Settings.language = language
        rebuildMenu()
    }

    @objc private func selectModel(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String else { return }
        Settings.modelID = id
        prepareModel()
    }

    @objc private func retryModel() {
        prepareModel()
    }

    @objc private func toggleAICleanup() {
        Settings.aiCleanup.toggle()
        rebuildMenu()
    }

    @objc private func openDictionary() {
        TextCleaner.ensureDictionaryExists()
        NSWorkspace.shared.open(TextCleaner.dictionaryURL)
    }

    @objc private func copyHistoryItem(_ sender: NSMenuItem) {
        guard let text = sender.representedObject as? String else { return }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
    }

    @objc private func toggleLaunchAtLogin() {
        let service = SMAppService.mainApp
        do {
            if service.status == .enabled {
                try service.unregister()
            } else {
                try service.register()
            }
        } catch {
            NSSound.beep()
        }
        rebuildMenu()
    }

    @objc private func openAccessibilitySettings() {
        let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
        NSWorkspace.shared.open(url)
    }
}
