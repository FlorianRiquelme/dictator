import AppKit
import SwiftUI

final class IndicatorModel: ObservableObject {
    enum State: Equatable {
        case recording
        case processing
        case success(String)
        case failure(String)
    }

    static let barCount = 26

    @Published var state: State = .recording
    @Published var levels: [CGFloat] = Array(repeating: 0, count: IndicatorModel.barCount)
    @Published var locked = false
    @Published var stopHint = "fn"

    func push(level: CGFloat) {
        levels.removeFirst()
        levels.append(level)
    }

    func resetLevels() {
        levels = Array(repeating: 0, count: Self.barCount)
    }
}

/// Scrolling live waveform driven by the recorder's RMS levels.
struct WaveformView: View {
    var levels: [CGFloat]
    var tint: Color

    var body: some View {
        HStack(spacing: 2.5) {
            ForEach(levels.indices, id: \.self) { i in
                Capsule()
                    .fill(tint.opacity(0.55 + 0.45 * levels[i]))
                    .frame(width: 3, height: 3 + levels[i] * 25)
            }
        }
        .frame(height: 28)
        .animation(.easeOut(duration: 0.12), value: levels)
    }
}

struct IndicatorView: View {
    @ObservedObject var model: IndicatorModel

    // Recording reads as a broadcast "on air" red on the dark glass pill;
    // locked mode escalates to ceremonial gold. State is also carried by the
    // mic/lock icon and label, so the pill never relies on color alone.
    private var tint: Color {
        switch model.state {
        case .recording: return model.locked ? Palette.gold : Palette.oxbloodBright
        case .processing: return .secondary
        case .success: return Palette.gold
        case .failure: return .secondary
        }
    }

    var body: some View {
        HStack(spacing: 9) {
            switch model.state {
            case .recording:
                Image(systemName: model.locked ? "lock.fill" : "mic.fill")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(tint)
                    .contentTransition(.symbolEffect(.replace))
                // Waves stay oxblood even in locked mode; the lock icon, label,
                // and border carry the ceremonial gold.
                WaveformView(levels: model.levels, tint: Palette.oxbloodBright)
                if model.locked {
                    Text("Martial Law")
                        .font(.system(size: 12, weight: .bold).smallCaps())
                        .foregroundStyle(Palette.gold)
                    Text("tap \(model.stopHint) to end the speech")
                        .foregroundStyle(.secondary)
                }
            case .processing:
                ProgressView()
                    .controlSize(.small)
                Text("Taking dictation…")
                    .foregroundStyle(.secondary)
            case .success(let text):
                Image(systemName: "laurel.leading")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Palette.gold)
                Text(text)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .foregroundStyle(.secondary)
                Image(systemName: "laurel.trailing")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Palette.gold)
            case .failure(let message):
                Image(systemName: "mic.slash.fill")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                Text(message)
                    .foregroundStyle(.secondary)
            }
        }
        .font(.system(size: 12, weight: .medium))
        .padding(.horizontal, 16)
        .padding(.vertical, 9)
        .frame(minWidth: 130, maxWidth: 420)
        .glassEffect(.regular, in: Capsule())
        .overlay(Capsule().strokeBorder(tint.opacity(model.state == .recording ? 0.5 : 0.18), lineWidth: 1))
        .shadow(color: model.state == .recording ? tint.opacity(0.35) : .black.opacity(0.3),
                radius: 14, y: model.state == .recording ? 0 : 5)
        .animation(.spring(duration: 0.3), value: model.state)
        .animation(.spring(duration: 0.3), value: model.locked)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Floating, click-through pill at the bottom center of the screen.
final class Indicator {
    private let model = IndicatorModel()
    private var hideWork: DispatchWorkItem?

    private lazy var panel: NSPanel = {
        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 480, height: 72),
            styleMask: [.nonactivatingPanel, .borderless],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel = true
        panel.level = .statusBar
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.contentView = NSHostingView(rootView: IndicatorView(model: model))
        return panel
    }()

    func show(_ state: IndicatorModel.State) {
        hideWork?.cancel()
        hideWork = nil
        if case .recording = state { model.resetLevels() }
        model.state = state
        model.locked = false
        position()
        panel.orderFrontRegardless()
    }

    func lock(stopHint: String) {
        model.stopHint = stopHint
        model.locked = true
    }

    /// Shows a transient confirmation (pasted text) before hiding.
    func flashSuccess(_ text: String) {
        flash(.success(text), for: 1.3)
    }

    /// Shows a transient failure hint before hiding — never fail silently.
    func flashFailure(_ message: String) {
        flash(.failure(message), for: 1.6)
    }

    private func flash(_ state: IndicatorModel.State, for duration: TimeInterval) {
        show(state)
        let work = DispatchWorkItem { [weak self] in self?.hide() }
        hideWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + duration, execute: work)
    }

    func hide() {
        hideWork?.cancel()
        hideWork = nil
        panel.orderOut(nil)
    }

    func setLevel(_ level: Float) {
        guard case .recording = model.state else { return }
        // Expand the quiet end of the range — raw speech RMS barely moves the
        // bars otherwise (typical levels sit around 0.1–0.4).
        let shaped = min(1, pow(CGFloat(level), 0.4) * 1.35)
        model.push(level: shaped)
    }

    private func position() {
        guard let screen = NSScreen.main else { return }
        let frame = screen.visibleFrame
        let size = panel.frame.size
        panel.setFrameOrigin(NSPoint(
            x: frame.midX - size.width / 2,
            y: frame.minY + 60
        ))
    }
}
