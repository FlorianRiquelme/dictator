import AppKit
import AVFoundation
import SwiftUI

struct SettingsView: View {
    var onHotkeyChange: (HotkeyConfig) -> Void

    @State private var hotkey = Settings.hotkey
    @State private var isRecording = false
    @State private var monitor: Any?
    @State private var axGranted = AXIsProcessTrusted()
    @State private var micGranted = AVCaptureDevice.authorizationStatus(for: .audio) == .authorized

    private let refresh = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Dictation Shortcut").font(.headline)
                HStack {
                    Text(isRecording ? "Press a key…" : hotkey.label)
                        .font(.system(.body, design: .monospaced))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .frame(minWidth: 110)
                        .background(
                            RoundedRectangle(cornerRadius: 6)
                                .fill(isRecording ? Color.accentColor.opacity(0.15) : Color.primary.opacity(0.06))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 6)
                                .strokeBorder(isRecording ? Color.accentColor : Color.primary.opacity(0.15))
                        )
                    Button(isRecording ? "Cancel" : "Change…") {
                        isRecording ? stopRecording() : startRecording()
                    }
                }
                Text("Hold to talk, release to insert. Double-tap for hands-free; tap again to stop.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Divider()

            VStack(alignment: .leading, spacing: 8) {
                Text("Permissions").font(.headline)
                permissionRow(
                    name: "Accessibility",
                    granted: axGranted,
                    detail: "Required for the global shortcut and pasting.",
                    pane: "Privacy_Accessibility"
                )
                permissionRow(
                    name: "Microphone",
                    granted: micGranted,
                    detail: "Required to record your voice.",
                    pane: "Privacy_Microphone"
                )
            }
        }
        .padding(20)
        .frame(width: 420)
        .onReceive(refresh) { _ in
            axGranted = AXIsProcessTrusted()
            micGranted = AVCaptureDevice.authorizationStatus(for: .audio) == .authorized
        }
        .onDisappear { stopRecording() }
    }

    private func permissionRow(name: String, granted: Bool, detail: String, pane: String) -> some View {
        HStack {
            Image(systemName: granted ? "checkmark.circle.fill" : "xmark.circle.fill")
                .foregroundStyle(granted ? .green : .red)
            VStack(alignment: .leading) {
                Text(name)
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if !granted {
                Button("Open Settings…") {
                    let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane)")!
                    NSWorkspace.shared.open(url)
                }
            }
        }
    }

    // MARK: - Shortcut recording

    private func startRecording() {
        isRecording = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged]) { event in
            handleCapture(event)
            return nil
        }
    }

    private func stopRecording() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        isRecording = false
    }

    private func handleCapture(_ event: NSEvent) {
        let keyCode = Int64(event.keyCode)
        if event.type == .flagsChanged {
            guard let label = HotkeyConfig.modifierLabel(for: keyCode),
                  let flag = HotkeyConfig.modifierFlag(for: keyCode) else { return }
            // Only accept the press, not the release.
            let cgFlags = CGEventFlags(rawValue: UInt64(event.modifierFlags.rawValue))
            guard cgFlags.contains(flag) else { return }
            apply(HotkeyConfig(keyCode: keyCode, isModifier: true, label: label))
        } else {
            if keyCode == 53 { // esc cancels
                stopRecording()
                return
            }
            apply(HotkeyConfig(keyCode: keyCode, isModifier: false, label: Self.keyLabel(for: event)))
        }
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

final class SettingsWindowController {
    private var window: NSWindow?

    func show(onHotkeyChange: @escaping (HotkeyConfig) -> Void) {
        if window == nil {
            let view = SettingsView(onHotkeyChange: onHotkeyChange)
            let window = NSWindow(
                contentRect: .zero,
                styleMask: [.titled, .closable],
                backing: .buffered,
                defer: false
            )
            window.title = "Dictator Settings"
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
