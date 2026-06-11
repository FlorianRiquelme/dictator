import AppKit
import AVFoundation

final class AppDelegate: NSObject, NSApplicationDelegate {
    private enum State {
        case idle
        case recording
        case processing
    }

    private var statusItem: NSStatusItem!
    private let hotkeyListener = HotkeyListener()
    private let recorder = AudioRecorder()
    private let transcriber = Transcriber()
    private let modelManager = ModelManager()
    private let indicator = Indicator()
    private let history = History()
    private let appState = AppState()
    private let settingsWindow = SettingsWindowController()
    private let historyWindow = HistoryWindowController()
    private let nationWindow = StateOfTheNationWindowController()
    private let onboardingWindow = OnboardingWindowController()

    private var state: State = .idle

    // Tap detection for Wispr-style hands-free mode:
    // hold = push-to-talk; double-tap = lock recording until the next tap.
    private var keyDownTime: Date?
    private var lastTapTime: Date?
    private var isLocked = false
    // Text selected when recording started → the speech may be an edit
    // instruction for it (AICleanup.edit decides instruction vs. dictation).
    private var selectionAtStart: String?
    private var pendingDiscard: DispatchWorkItem?
    private let tapMaxDuration: TimeInterval = 0.35
    private let doubleTapWindow: TimeInterval = 0.4

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        // ggml's Metal backend SIGABRTs in an exit-time static destructor
        // (ggml_metal_rsets_free via __cxa_finalize) once a model was loaded.
        // Skip atexit teardown entirely; the OS reclaims everything anyway.
        // All persistent state (settings, history, dictionary) is written
        // synchronously at mutation time, so nothing is lost.
        _exit(0)
    }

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
        hotkeyListener.onEscape = { [weak self] in self?.escapePressed() }

        modelManager.onProgress = { [weak self] progress in
            self?.appState.modelPhase = .downloading(progress)
            self?.rebuildMenu()
        }
        modelManager.onFinished = { [weak self] url in
            guard let self else { return }
            if let url {
                self.loadModel(at: url)
            } else {
                self.appState.modelPhase = .failed
                self.rebuildMenu()
            }
        }

        if Settings.onboardingDone {
            requestPermissions()
        } else {
            // First run: the onboarding walks through permissions instead of
            // firing both system prompts blindly at launch.
            onboardingWindow.show(appState: appState) {
                Settings.onboardingDone = true
            }
        }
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
        modelManager.ensureVADModel()
        let model = WhisperModel.byID(Settings.modelID)
        if modelManager.isDownloaded(model) {
            loadModel(at: modelManager.localURL(for: model))
        } else {
            appState.modelPhase = .downloading(0)
            rebuildMenu()
            modelManager.download(model)
        }
    }

    private func loadModel(at url: URL) {
        appState.modelPhase = .loading
        rebuildMenu()
        transcriber.load(modelPath: url.path) { [weak self] success in
            self?.appState.modelPhase = success ? .ready : .failed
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

        guard state == .idle, appState.modelPhase == .ready else { return }
        selectionAtStart = (Settings.aiCleanup && AICleanup.isAvailable) ? Selection.read() : nil
        do {
            try recorder.start()
            state = .recording
            keyDownTime = Date()
            indicator.show(.recording)
            updateStatusIcon()
            playSound("Pop", volume: 0.3)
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
            let work = DispatchWorkItem { [weak self] in
                guard let self else { return }
                self.cancelRecording()
                self.indicator.flashFailure("Hold \(self.hotkeyListener.config.label) to issue a decree")
            }
            pendingDiscard = work
            DispatchQueue.main.asyncAfter(deadline: .now() + doubleTapWindow, execute: work)
        } else {
            stopAndProcess()
        }
    }

    private func escapePressed() {
        guard state == .recording else { return }
        pendingDiscard?.cancel()
        cancelRecording()
        indicator.flashFailure("Decree withdrawn")
    }

    private func cancelRecording() {
        guard state == .recording else { return }
        _ = recorder.stop()
        pendingDiscard = nil
        isLocked = false
        lastTapTime = nil
        selectionAtStart = nil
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
        playSound("Tink", volume: 0.15)

        // Ignore accidental taps shorter than half a second.
        guard samples.count > Int(AudioRecorder.sampleRate / 2) else {
            state = .idle
            indicator.flashFailure("Too short — the people expect a real speech")
            updateStatusIcon()
            return
        }

        let duration = Double(samples.count) / AudioRecorder.sampleRate
        state = .processing
        indicator.show(.processing)
        updateStatusIcon()

        let selection = selectionAtStart
        selectionAtStart = nil
        transcriber.transcribe(samples: samples,
                               language: Settings.language,
                               prompt: TextCleaner.vocabularyPrompt(),
                               vadModelPath: modelManager.vadModelPath) { [weak self] text in
            guard let self else { return }
            let raw = (text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let cleaned = TextCleaner.clean(raw)
            guard !cleaned.isEmpty else {
                self.finish(nil, raw: nil, duration: duration)
                return
            }
            if Settings.aiCleanup && AICleanup.isAvailable {
                Task {
                    let result: String
                    if let selection, let edited = await AICleanup.edit(selection: selection, speech: cleaned) {
                        result = edited
                    } else {
                        result = await AICleanup.clean(cleaned)
                    }
                    await MainActor.run { self.finish(result, raw: raw, duration: duration) }
                }
            } else {
                self.finish(cleaned, raw: raw, duration: duration)
            }
        }
    }

    private func finish(_ text: String?, raw: String?, duration: TimeInterval) {
        state = .idle
        updateStatusIcon()
        guard let text, !text.isEmpty else {
            indicator.flashFailure("The scribe heard nothing")
            return
        }
        Paster.paste(text)
        history.add(text, raw: raw, duration: duration)
        indicator.flashSuccess(Self.propaganda.randomElement()!)
        rebuildMenu()
    }

    /// Success flash lines — the regime celebrates every decree.
    private static let propaganda = [
        "Glorious.",
        "The people rejoice.",
        "History will remember this.",
        "Another flawless decree.",
        "Approval rating: 100%. As always.",
        "The nation applauds as one.",
        "Statues will be erected.",
        "The scribe weeps with gratitude.",
        "Decree enacted. Resistance: none.",
        "The Ministry approves.",
        "Inscribed in the eternal record.",
        "The Five-Year Plan advances.",
    ]

    private func playSound(_ name: String, volume: Float) {
        guard Settings.soundFeedback, let sound = NSSound(named: name) else { return }
        sound.volume = volume
        sound.play()
    }

    // MARK: - Status item & menu

    private func updateStatusIcon() {
        let symbol: String
        switch state {
        case .idle: symbol = "crown.fill"
        case .recording: symbol = "waveform"
        case .processing: symbol = "hourglass"
        }
        let image = NSImage(systemSymbolName: symbol, accessibilityDescription: "Dictator")
        image?.isTemplate = true
        statusItem.button?.image = image
    }

    private func rebuildMenu() {
        let menu = NSMenu()

        menu.addItem(disabledItem(statusLine()))
        menu.addItem(disabledItem("Hold \(hotkeyListener.config.label) and address the nation — double-tap to seize the floor"))
        menu.addItem(.separator())

        if !AXIsProcessTrusted() {
            let item = NSMenuItem(title: "⚠️ Grant absolute power (Accessibility)…",
                                  action: #selector(openAccessibilitySettings), keyEquivalent: "")
            item.target = self
            menu.addItem(item)
            menu.addItem(.separator())
        }

        if case .failed = appState.modelPhase {
            let item = NSMenuItem(title: "⚠️ The regime has collapsed — retry download",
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
            let recentItem = NSMenuItem(title: "Recent Decrees", action: nil, keyEquivalent: "")
            recentItem.submenu = recentMenu
            menu.addItem(recentItem)
        }

        let historyItem = NSMenuItem(title: "State Archives…", action: #selector(openHistory), keyEquivalent: "h")
        historyItem.target = self
        menu.addItem(historyItem)

        // Needs the on-device model; greyed out when Apple Intelligence is off.
        let nationItem = NSMenuItem(title: "State of the Nation…", action: #selector(openStateOfTheNation), keyEquivalent: "")
        nationItem.target = AICleanup.isAvailable ? self : nil
        menu.addItem(nationItem)

        let settingsItem = NSMenuItem(title: "Settings…", action: #selector(openSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Overthrow Dictator", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        menu.addItem(quitItem)

        statusItem.menu = menu
    }

    private func statusLine() -> String {
        switch appState.modelPhase {
        case .missing: return "Powerless — model not downloaded"
        case .downloading(let progress): return "Seizing power… \(Int(progress * 100))%"
        case .loading: return "Consolidating power…"
        case .ready: return "The Dictator is listening"
        case .failed: return "Coup failed — model didn't load"
        }
    }

    private func disabledItem(_ title: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.isEnabled = false
        return item
    }

    // MARK: - Actions

    @objc private func openSettings() {
        settingsWindow.show(
            appState: appState,
            modelManager: modelManager,
            onHotkeyChange: { [weak self] config in
                self?.hotkeyListener.config = config
                self?.rebuildMenu()
            },
            onSelectModel: { [weak self] id in
                Settings.modelID = id
                self?.prepareModel()
            }
        )
    }

    @objc private func openHistory() {
        historyWindow.show(history: history)
    }

    @objc private func openStateOfTheNation() {
        nationWindow.show(history: history)
    }

    @objc private func retryModel() {
        prepareModel()
    }

    @objc private func copyHistoryItem(_ sender: NSMenuItem) {
        guard let text = sender.representedObject as? String else { return }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
    }

    @objc private func openAccessibilitySettings() {
        let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
        NSWorkspace.shared.open(url)
    }
}
