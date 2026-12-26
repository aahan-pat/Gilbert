import AppKit

/// Scrolling, and the typing cursor that has to stay in view.
extension PromptBox {
    // MARK: - Scrolling

    var isAtEnd: Bool {
        scrollView.contentView.bounds.maxY >= document.frame.height - configuration.lineHeight / 2
    }

    func scrollToEnd() {
        document.scroll(
            NSPoint(x: 0, y: max(0, document.frame.height - scrollView.contentView.bounds.height)))
    }

    /// Follows new text, unless the user has scrolled up to read something.
    func keepingPlace(_ change: () -> Void) {
        let wasAtEnd = isAtEnd
        change()
        updateLayout()
        if wasAtEnd { scrollToEnd() }
    }

    @objc func didScroll() {
        fadeEdges()
    }

    /// Fades an edge when there is more to see past it. Otherwise only trims the margin.
    func fadeEdges() {
        let visible = scrollView.contentView.bounds
        let height = max(1, visible.height)
        let start = (Self.inset - 1) / height
        func end(hidden: Double) -> Double {
            (Self.inset + min(max(0, hidden), configuration.lineHeight * 0.7)) / height
        }
        let bottom = end(hidden: document.frame.height - visible.maxY)
        let top = end(hidden: visible.minY)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        edgeFade.frame = NSRect(origin: .zero, size: scrollView.frame.size)
        edgeFade.locations = [start, bottom, 1 - top, 1 - start].map { NSNumber(value: $0) }
        CATransaction.commit()
    }

    /// Text that follows the cursor always stays ahead of it, so it can't be hovered.
    /// While there is something to scroll, this puts an invisible window under the cursor.
    func updateScrollCatcher() {
        if panel.isVisible, panel.isKeyWindow, isFollowing || !hasConversation,
            document.frame.height > panel.frame.height
        {
            scrollCatcher.follow(NSEvent.mouseLocation)
        } else if scrollCatcher.isVisible {
            scrollCatcher.orderOut(nil)
        }
    }

    // MARK: - Typing cursor

    func updateCaret() {
        let point = caretPoint()
        caret.setFrameOrigin(
            NSPoint(
                x: Self.inset + min(point.x, configuration.textWidth - style.indent),
                y: Self.inset + point.y + style.caretTop))
        let isSelecting = textView.selectedRange().length > 0
        caret.isHidden = isSelecting || !caretIsOn
        if !caret.isHidden { caret.restartBlinking() }
    }

    /// Brings the caret's whole line into view, including the space above and below it.
    func scrollToCaret() {
        textView.scrollToVisible(
            NSRect(
                x: 0, y: caretPoint().y, width: 1,
                height: configuration.lineHeight + Self.inset * 2))
    }

    /// Where the next typed letter goes: the top-left of its spot in the text.
    private func caretPoint() -> NSPoint {
        guard let layoutManager = textView.layoutManager, let storage = textView.textStorage
        else { return .zero }
        let index = textView.selectedRange().location
        let length = storage.length
        if index < length {
            let glyph = layoutManager.glyphIndexForCharacter(at: index)
            let line = layoutManager.lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil)
            return NSPoint(x: layoutManager.location(forGlyphAt: glyph).x, y: line.minY)
        }
        // An empty text, or one ending in a line break, has an extra blank last line.
        if length == 0 || layoutManager.extraLineFragmentTextContainer != nil {
            return NSPoint(x: 0, y: layoutManager.extraLineFragmentRect.minY)
        }
        let glyph = layoutManager.numberOfGlyphs - 1
        let line = layoutManager.lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil)
        // The bounding rectangle would also count the glow, so add the letter's own width.
        let font =
            storage.attribute(.font, at: length - 1, effectiveRange: nil) as? NSFont
            ?? style.font
        let letterWidth = font.advancement(forCGGlyph: layoutManager.cgGlyph(at: glyph)).width
        return NSPoint(
            x: layoutManager.location(forGlyphAt: glyph).x + letterWidth, y: line.minY)
    }
}
