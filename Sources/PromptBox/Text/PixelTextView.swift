import AppKit

/// A see-through text view that wraps at a fixed width. Used for every piece of text.
final class PixelTextView: NSTextView {
    /// Set to handle key presses somewhere else.
    var onKeyDown: ((NSEvent) -> Void)?

    /// A text view doesn't keep its storage alive when built by hand, so this does.
    private let ownedStorage: NSTextStorage

    init(wrapWidth: Double, inset: Double, editable: Bool) {
        ownedStorage = NSTextStorage()
        let layoutManager = NSLayoutManager()
        layoutManager.usesFontLeading = false  // Keeps lineHeight exact for every font.
        ownedStorage.addLayoutManager(layoutManager)
        let container = NSTextContainer(
            size: NSSize(width: wrapWidth, height: .greatestFiniteMagnitude))
        container.lineFragmentPadding = 0
        container.widthTracksTextView = false
        layoutManager.addTextContainer(container)
        super.init(frame: .zero, textContainer: container)

        textContainerInset = NSSize(width: inset, height: inset)
        isHorizontallyResizable = false
        isVerticallyResizable = false
        drawsBackground = false
        isEditable = editable
        isRichText = false
        allowsUndo = editable
        isContinuousSpellCheckingEnabled = false
        isAutomaticSpellingCorrectionEnabled = false
        isAutomaticQuoteSubstitutionEnabled = false
        isAutomaticDashSubstitutionEnabled = false
        isAutomaticTextReplacementEnabled = false
        insertionPointColor = .clear  // CaretView replaces the standard one.
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    var wrapWidth: Double {
        get { Double(textContainer?.size.width ?? 0) }
        set { textContainer?.size.width = newValue }
    }

    /// Height of the text itself, without the inset.
    var textHeight: Double {
        guard let layoutManager, let textContainer else { return 0 }
        layoutManager.ensureLayout(for: textContainer)
        return layoutManager.usedRect(for: textContainer).height.rounded(.up)
    }

    func show(_ text: NSAttributedString) {
        ownedStorage.setAttributedString(text)
    }

    func append(_ text: NSAttributedString) {
        ownedStorage.append(text)
    }

    override func keyDown(with event: NSEvent) {
        if let onKeyDown { onKeyDown(event) } else { super.keyDown(with: event) }
    }
}

/// Lays out its contents from the top down.
final class FlippedView: NSView {
    override var isFlipped: Bool { true }
}
