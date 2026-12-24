import AppKit

/// What keys do, and what happens when the textbox gets or loses the keyboard.
extension PromptBox: NSTextViewDelegate, NSWindowDelegate {
    /// Does what a key is set to do. Returns false if it isn't one of the textbox's keys.
    func handle(_ event: NSEvent) -> Bool {
        // While composing, such as in Japanese, Return and Escape belong to the composing.
        guard !textView.hasMarkedText(), let pressed = Shortcut(event) else { return false }
        let keys = configuration.keys
        let action: (() -> Void)? =
            switch pressed {
            case keys.send: submit
            case keys.close: escape
            case keys.newConversation: startNewConversation
            case keys.settings: { [weak self] in self?.onOpenSettings?() }
            default: nil
            }
        guard let action else { return false }
        if !event.isARepeat { action() }
        return true
    }

    public func textDidChange(_ notification: Notification) {
        colorTyping()
        updateLayout()
        scrollToCaret()
        onType?()
    }

    public func textViewDidChangeSelection(_ notification: Notification) {
        updateCaret()
        if textView.selectedRange().length == 0 { scrollToCaret() }
    }

    public func textView(_ textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        switch selector {
        case #selector(NSResponder.insertNewline(_:)):
            // Reached by the number pad's Enter, or when another key sends the question.
            guard configuration.keys.send == Shortcut("return") else { return false }
            submit()
            return true
        case #selector(NSResponder.cancelOperation(_:)):
            if configuration.keys.close == Shortcut("escape") { escape() }
            return true
        case #selector(NSResponder.deleteBackward(_:))
        where textView.string.isEmpty && attachment != nil:
            removeAttachment()
            return true
        default:
            return false
        }
    }

    public func windowDidBecomeKey(_ notification: Notification) {
        caretIsOn = true
        updateCaret()
        updateScrollCatcher()
    }

    /// Clicking elsewhere dismisses an unsent question but leaves a conversation open.
    public func windowDidResignKey(_ notification: Notification) {
        guard hasConversation || isPinned else { return hide() }
        caretIsOn = false
        updateCaret()
        updateScrollCatcher()
    }
}
