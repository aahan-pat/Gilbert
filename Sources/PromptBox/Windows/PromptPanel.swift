import AppKit

/// Accepts typing without making Gilbert the active app, so the app you were using
/// stays in front and gets the keyboard back when the textbox closes.
final class PromptPanel: NSPanel {
    /// Sees every key first. Returns true if it was one of the textbox's own keys.
    var onKey: ((NSEvent) -> Bool)?
    /// Copies something useful when no text is selected. Returns false if there is nothing.
    var onCopyWithoutSelection: (() -> Bool)?

    init() {
        super.init(
            contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: false)
        isReleasedWhenClosed = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        // Setting this explicitly makes see-through areas receive the mouse too.
        // Otherwise scrolling between letters would scroll the app underneath.
        ignoresMouseEvents = false
        level = .floating
        hidesOnDeactivate = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
    }

    override var canBecomeKey: Bool { true }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, onKey?(event) == true { return }
        super.sendEvent(event)
    }

    /// Reached when no text view is taking input, such as while an answer arrives. Doing
    /// nothing avoids the alert sound.
    override func keyDown(with event: NSEvent) {}

    /// Keys with Command arrive here before `sendEvent`.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if event.type == .keyDown, onKey?(event) == true { return true }
        let action = EditingShortcut.action(for: event)
        if action == #selector(NSText.copy(_:)),
            ((firstResponder as? NSTextView)?.selectedRange().length ?? 0) == 0,
            onCopyWithoutSelection?() == true
        {
            return true
        }
        if let action, firstResponder?.tryToPerform(action, with: nil) == true { return true }
        return super.performKeyEquivalent(with: event)
    }
}
