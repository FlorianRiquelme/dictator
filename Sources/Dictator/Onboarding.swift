import AppKit
import AVFoundation
import SwiftUI

struct OnboardingView: View {
    @ObservedObject var appState: AppState
    var onFinished: () -> Void

    @State private var step = 0
    @State private var axGranted = AXIsProcessTrusted()
    @State private var micGranted = AVCaptureDevice.authorizationStatus(for: .audio) == .authorized
    @State private var playground = ""

    private let refresh = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(spacing: 0) {
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .padding(28)

            Divider()
            HStack {
                ForEach(0..<3) { i in
                    Circle()
                        .fill(i == step ? Palette.oxblood : Palette.ink.opacity(0.15))
                        .frame(width: 7, height: 7)
                }
                Spacer()
                switch step {
                case 0:
                    Button("Seize Power") { step = 1 }
                        .buttonStyle(.decree)
                        .disabled(!(axGranted && micGranted))
                case 1:
                    Button("Onward") { step = 2 }
                        .buttonStyle(.decree)
                        .disabled(appState.modelPhase != .ready)
                default:
                    Button("Begin Your Reign") { onFinished() }
                        .buttonStyle(.decree)
                }
            }
            .padding(16)
        }
        .frame(width: 480, height: 440)
        .background(Palette.surface)
        .tint(Palette.oxblood)
        .onReceive(refresh) { _ in
            axGranted = AXIsProcessTrusted()
            micGranted = AVCaptureDevice.authorizationStatus(for: .audio) == .authorized
        }
    }

    @ViewBuilder
    private var content: some View {
        switch step {
        case 0: permissionsStep
        case 1: modelStep
        default: tryItStep
        }
    }

    // MARK: Step 1 — Welcome & permissions

    private var permissionsStep: some View {
        VStack(alignment: .leading, spacing: 18) {
            header(icon: "crown.fill",
                   title: "Welcome, Supreme Leader",
                   subtitle: "Local dictation for your Mac. Hold a key, speak, and your word becomes text at the cursor — and like any good dictatorship, nothing ever leaves the country.")

            Text("Every regime rests on two pillars:")
                .font(.headline)

            grantRow(name: "Microphone",
                     detail: "To hear your every word.",
                     granted: micGranted) {
                AVCaptureDevice.requestAccess(for: .audio) { granted in
                    DispatchQueue.main.async { micGranted = granted }
                }
            }

            grantRow(name: "Accessibility",
                     detail: "Absolute power — needed for the global shortcut and to type your decrees anywhere.",
                     granted: axGranted) {
                let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
                AXIsProcessTrustedWithOptions(options)
                let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
                NSWorkspace.shared.open(url)
            }
        }
    }

    private func grantRow(name: String, detail: String, granted: Bool, action: @escaping () -> Void) -> some View {
        HStack {
            Image(systemName: granted ? "checkmark.circle.fill" : "circle.dashed")
                .font(.system(size: 18))
                .foregroundStyle(granted ? Palette.gold : .secondary)
            VStack(alignment: .leading) {
                Text(name)
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if !granted {
                Button("Bestow…", action: action)
            }
        }
        .padding(12)
        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 10))
    }

    // MARK: Step 2 — Model download

    private var modelStep: some View {
        VStack(alignment: .leading, spacing: 18) {
            header(icon: "arrow.down.circle",
                   title: "Recruit your scribe",
                   subtitle: "Dictator transcribes with Whisper, fully on-device. The scribe is hired once and then serves you loyally, offline, forever.")

            VStack(alignment: .leading, spacing: 10) {
                switch appState.modelPhase {
                case .missing:
                    Label("Summoning a scribe…", systemImage: "hourglass")
                        .foregroundStyle(.secondary)
                case .downloading(let progress):
                    ProgressView(value: progress) {
                        Text("Recruiting \(WhisperModel.byID(Settings.modelID).label)")
                    } currentValueLabel: {
                        Text("\(Int(progress * 100))%")
                    }
                case .loading:
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small)
                        Text("The scribe reports for duty…")
                    }
                case .ready:
                    Label("The scribe awaits your orders", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(Palette.gold)
                case .failed:
                    Label("The recruit deserted — check your connection. You can retry from the menu bar.", systemImage: "exclamationmark.triangle")
                        .foregroundStyle(Palette.oxbloodBright)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 10))
        }
    }

    // MARK: Step 3 — Try it

    private var tryItStep: some View {
        VStack(alignment: .leading, spacing: 18) {
            header(icon: "waveform",
                   title: "Issue your first decree",
                   subtitle: "Click into the field below, hold \(Settings.hotkey.label), address the nation, and release. Double-tap \(Settings.hotkey.label) to declare martial law (hands-free); Esc withdraws the decree.")

            TextEditor(text: $playground)
                .font(.body)
                .scrollContentBackground(.hidden)
                .padding(8)
                .frame(minHeight: 120)
                .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color.primary.opacity(0.12)))
                .overlay(alignment: .topLeading) {
                    if playground.isEmpty {
                        Text("Your first decree will be inscribed here…")
                            .foregroundStyle(.tertiary)
                            .padding(.top, 8)
                            .padding(.leading, 13)
                            .allowsHitTesting(false)
                    }
                }

            Text("Tip: teach the scribe names and jargon under Settings → Censorship so they always come out right.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func header(icon: String, title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 30, weight: .medium))
                .foregroundStyle(Palette.oxblood)
            Text(title).bannerText()
            Text(subtitle).foregroundStyle(.secondary)
        }
    }
}

final class OnboardingWindowController {
    private var window: NSWindow?

    func show(appState: AppState, onFinished: @escaping () -> Void) {
        if window == nil {
            let view = OnboardingView(appState: appState) { [weak self] in
                onFinished()
                self?.window?.close()
            }
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 480, height: 440),
                styleMask: [.titled, .closable],
                backing: .buffered,
                defer: false
            )
            window.title = "Coronation"
            window.contentView = NSHostingView(rootView: view)
            window.isReleasedWhenClosed = false
            window.center()
            self.window = window
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }
}
