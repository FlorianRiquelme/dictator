import AppKit

/// Listens globally for press/release of the configured dictation key via a
/// listen-only CGEvent tap. Requires Accessibility permission.
final class HotkeyListener {
    var onDown: (() -> Void)?
    var onUp: (() -> Void)?
    /// Fired on Esc key-down; the delegate ignores it unless a recording is active.
    var onEscape: (() -> Void)?
    var config: HotkeyConfig = Settings.hotkey

    private var tap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var isDown = false

    @discardableResult
    func start() -> Bool {
        stop()
        let mask: CGEventMask =
            (1 << CGEventType.flagsChanged.rawValue) |
            (1 << CGEventType.keyDown.rawValue) |
            (1 << CGEventType.keyUp.rawValue)
        let callback: CGEventTapCallBack = { _, type, event, refcon in
            guard let refcon else { return Unmanaged.passUnretained(event) }
            let listener = Unmanaged<HotkeyListener>.fromOpaque(refcon).takeUnretainedValue()
            listener.handle(type: type, event: event)
            return Unmanaged.passUnretained(event)
        }
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .listenOnly,
            eventsOfInterest: mask,
            callback: callback,
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else { return false }

        self.tap = tap
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        runLoopSource = source
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        return true
    }

    var isRunning: Bool { tap != nil }

    func stop() {
        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
            runLoopSource = nil
        }
        if let tap {
            CGEvent.tapEnable(tap: tap, enable: false)
            self.tap = nil
        }
        isDown = false
    }

    private func handle(type: CGEventType, event: CGEvent) {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return
        }
        let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
        if keyCode == 53, type == .keyDown { // esc
            DispatchQueue.main.async { [self] in onEscape?() }
            return
        }
        guard keyCode == config.keyCode else { return }

        let pressed: Bool
        if config.isModifier {
            guard type == .flagsChanged, let flag = config.flag else { return }
            pressed = event.flags.contains(flag)
        } else {
            guard type == .keyDown || type == .keyUp else { return }
            if type == .keyDown, event.getIntegerValueField(.keyboardEventAutorepeat) != 0 {
                return
            }
            pressed = type == .keyDown
        }

        guard pressed != isDown else { return }
        isDown = pressed
        DispatchQueue.main.async { [self] in
            pressed ? onDown?() : onUp?()
        }
    }
}
