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
                        .fill(i == step ? Color.accentColor : Color.primary.opacity(0.15))
                        .frame(width: 7, height: 7)
                }
                Spacer()
                switch step {
                case 0:
                    Button("Continue") { step = 1 }
                        .buttonStyle(.borderedProminent)
                        .disabled(!(axGranted && micGranted))
                case 1:
                    Button("Continue") { step = 2 }
                        .buttonStyle(.borderedProminent)
                        .disabled(appState.modelPhase != .ready)
                default:
                    Button("Start Dictating") { onFinished() }
                        .buttonStyle(.borderedProminent)
                }
            }
            .padding(16)
        }
        .frame(width: 480, height: 440)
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
            header(icon: "mic.fill",
                   title: "Welcome to Dictator",
                   subtitle: "Local dictation for your Mac. Hold a key, speak, and the text appears at your cursor — nothing ever leaves this machine.")

            Text("Dictator needs two permissions:")
                .font(.headline)

            grantRow(name: "Microphone",
                     detail: "To record your voice.",
                     granted: micGranted) {
                AVCaptureDevice.requestAccess(for: .audio) { granted in
                    DispatchQueue.main.async { micGranted = granted }
                }
            }

            grantRow(name: "Accessibility",
                     detail: "For the global shortcut and inserting text at the cursor.",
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
                .foregroundStyle(granted ? .green : .secondary)
            VStack(alignment: .leading) {
                Text(name)
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if !granted {
                Button("Grant…", action: action)
            }
        }
        .padding(12)
        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 10))
    }

    // MARK: Step 2 — Model download

    private var modelStep: some View {
        VStack(alignment: .leading, spacing: 18) {
            header(icon: "arrow.down.circle",
                   title: "Speech model",
                   subtitle: "Dictator transcribes with Whisper, fully on-device. The model downloads once and then works offline forever.")

            VStack(alignment: .leading, spacing: 10) {
                switch appState.modelPhase {
                case .missing:
                    Label("Waiting for download to start…", systemImage: "hourglass")
                        .foregroundStyle(.secondary)
                case .downloading(let progress):
                    ProgressView(value: progress) {
                        Text("Downloading \(WhisperModel.byID(Settings.modelID).label)")
                    } currentValueLabel: {
                        Text("\(Int(progress * 100))%")
                    }
                case .loading:
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small)
                        Text("Loading model…")
                    }
                case .ready:
                    Label("Model ready", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                case .failed:
                    Label("Download failed — check your connection. You can retry from the menu bar.", systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.red)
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
                   title: "Try it",
                   subtitle: "Click into the field below, hold \(Settings.hotkey.label), speak, and release. Double-tap \(Settings.hotkey.label) for hands-free mode; Esc cancels.")

            TextEditor(text: $playground)
                .font(.body)
                .scrollContentBackground(.hidden)
                .padding(8)
                .frame(minHeight: 120)
                .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color.primary.opacity(0.12)))

            Text("Tip: add names and jargon under Settings → Dictionary so they always come out right.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func header(icon: String, title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 30, weight: .medium))
                .foregroundStyle(Color.accentColor)
            Text(title).font(.title2.bold())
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
            window.title = "Welcome"
            window.contentView = NSHostingView(rootView: view)
            window.isReleasedWhenClosed = false
            window.center()
            self.window = window
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }
}
