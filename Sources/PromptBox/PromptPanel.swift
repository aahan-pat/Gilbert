import AppKit

/// Accepts typing without making Gilbert the active app, so the app you were using
/// stays in front and gets the keyboard back when the textbox closes.
final class PromptPanel: NSPanel {
    var onEscape: (() -> Void)?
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

    /// Reached when no text view is taking input, such as while an answer arrives.
    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { onEscape?() }
    }

    /// Editing shortcuts normally come from an Edit menu, which a menu bar app lacks.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let modifiers = event.modifierFlags.intersection([.command, .shift, .option, .control])
        let action: Selector? =
            switch (modifiers, event.charactersIgnoringModifiers?.lowercased()) {
            case (.command, "x"): #selector(NSText.cut(_:))
            case (.command, "c"): #selector(NSText.copy(_:))
            case (.command, "v"): #selector(NSText.paste(_:))
            case (.command, "a"): #selector(NSText.selectAll(_:))
            case (.command, "z"): Selector(("undo:"))
            case ([.command, .shift], "z"): Selector(("redo:"))
            default: nil
            }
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
