import AppKit
import ApplicationServices

/// Reads the selected text of the focused UI element via the Accessibility
/// API (the same permission the event tap already requires). Returns nil when
/// nothing is selected or the app doesn't expose its selection (some
/// Electron/web views don't).
enum Selection {
    /// Selections longer than this are ignored — the on-device model's
    /// context is small, and a whole-document ⌘A is never an edit target.
    private static let maxLength = 4000

    static func read() -> String? {
        let system = AXUIElementCreateSystemWide()
        var focusedRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(system, kAXFocusedUIElementAttribute as CFString, &focusedRef) == .success,
              let focusedRef,
              CFGetTypeID(focusedRef) == AXUIElementGetTypeID() else { return nil }
        let element = focusedRef as! AXUIElement

        var selectedRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXSelectedTextAttribute as CFString, &selectedRef) == .success,
              let text = selectedRef as? String,
              !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              text.count <= maxLength else { return nil }
        return text
    }
}
