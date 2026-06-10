import AppKit
import SwiftUI

final class IndicatorModel: ObservableObject {
    enum State {
        case recording
        case processing
    }

    @Published var state: State = .recording
    @Published var level: CGFloat = 0
    @Published var locked = false
    @Published var stopHint = "fn"
}

struct IndicatorView: View {
    @ObservedObject var model: IndicatorModel

    var body: some View {
        HStack(spacing: 8) {
            switch model.state {
            case .recording:
                Circle()
                    .fill(Color.red)
                    .frame(width: 9, height: 9)
                    .scaleEffect(1 + model.level * 1.4)
                    .animation(.easeOut(duration: 0.1), value: model.level)
                Text(model.locked ? "Recording — tap \(model.stopHint) to stop" : "Listening…")
            case .processing:
                ProgressView()
                    .controlSize(.small)
                Text("Transcribing…")
            }
        }
        .font(.system(size: 12, weight: .medium))
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(.white.opacity(0.15)))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Floating, click-through pill at the bottom center of the screen.
final class Indicator {
    private let model = IndicatorModel()
    private lazy var panel: NSPanel = {
        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 320, height: 48),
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
        model.state = state
        model.locked = false
        if state == .processing { model.level = 0 }
        position()
        panel.orderFrontRegardless()
    }

    func lock(stopHint: String) {
        model.stopHint = stopHint
        model.locked = true
    }

    func hide() {
        panel.orderOut(nil)
    }

    func setLevel(_ level: Float) {
        model.level = CGFloat(level)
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
