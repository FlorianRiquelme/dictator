import AppKit

/// Listens globally for the configured dictation chord (any set of keys held
/// together) via a CGEvent tap. The chord is down while every constituent key
/// is held. Key events that complete the chord are swallowed so combos like
/// ⌥ Space don't also type into the frontmost app; everything else (including
/// Esc) passes through. Requires Accessibility permission.
final class HotkeyListener {
    var onDown: (() -> Void)?
    var onUp: (() -> Void)?
    /// Fired on Esc key-down; the delegate ignores it unless a recording is active.
    var onEscape: (() -> Void)?
    var config: HotkeyConfig = Settings.hotkey {
        didSet {
            isDown = false
            pressedKeys.removeAll()
            swallowedKeys.removeAll()
        }
    }

    private var tap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var isDown = false
    private var pressedKeys = Set<Int64>()
    private var swallowedKeys = Set<Int64>()

    private var chordDown: Bool { config.keys.allSatisfy { pressedKeys.contains($0.keyCode) } }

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
            return listener.handle(type: type, event: event) ? nil : Unmanaged.passUnretained(event)
        }
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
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
        pressedKeys.removeAll()
        swallowedKeys.removeAll()
    }

    /// Returns true when the event was consumed by the hotkey and must not
    /// reach the frontmost app.
    private func handle(type: CGEventType, event: CGEvent) -> Bool {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return false
        }
        let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
        if keyCode == 53, type == .keyDown { // esc
            DispatchQueue.main.async { [self] in onEscape?() }
            return false
        }
        guard let key = config.keys.first(where: { $0.keyCode == keyCode }) else { return false }

        if key.isModifier {
            guard type == .flagsChanged, let flag = key.flag else { return false }
            if event.flags.contains(flag) {
                pressedKeys.insert(keyCode)
            } else {
                pressedKeys.remove(keyCode)
            }
            update(pressed: chordDown)
            return false // modifiers don't type anything; let them through
        }

        switch type {
        case .keyDown:
            if event.getIntegerValueField(.keyboardEventAutorepeat) != 0 {
                return isDown || swallowedKeys.contains(keyCode)
            }
            pressedKeys.insert(keyCode)
            guard chordDown else { return false } // incomplete chord: the key types normally
            update(pressed: true)
            swallowedKeys.insert(keyCode)
            return true
        case .keyUp:
            pressedKeys.remove(keyCode)
            update(pressed: chordDown)
            return swallowedKeys.remove(keyCode) != nil
        default:
            return false
        }
    }

    private func update(pressed: Bool) {
        guard pressed != isDown else { return }
        isDown = pressed
        DispatchQueue.main.async { [self] in
            pressed ? onDown?() : onUp?()
        }
    }
}
