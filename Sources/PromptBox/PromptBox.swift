import AppKit

/// Text typed straight onto the screen, with no box around it. Lines wrap at a fixed
/// width and move up as more are added; long text scrolls. Return submits, Escape or
/// clicking away closes.
@MainActor
public final class PromptBox: NSObject, NSTextViewDelegate, NSWindowDelegate {
    /// Room around the text for its glow.
    static let inset = 6.0
    static let scrollerWidth = 12.0

    /// Called with the text when Return is pressed. Not called for blank text.
    public var onSubmit: ((String) -> Void)?

    /// Called after the textbox closes, however it was closed.
    public var onClose: (() -> Void)?

    public var isVisible: Bool { panel.isVisible }

    let configuration: Configuration
    let style: TextStyle
    var width: Double { configuration.textWidth + Self.inset * 2 + Self.scrollerWidth }

    let panel = PromptPanel()
    private let scrollCatcher = ScrollCatcher()
    let textView: NSTextView
    let caret: CaretView
    private let scrollView = NSScrollView()
    private let edgeFade = CAGradientLayer()
    private let layoutManager = NSLayoutManager()
    private let container: NSTextContainer
    private let storage = NSTextStorage()
    /// The bottom-left corner stays here while the text grows upward.
    private var origin = NSPoint.zero
    private var visibleLines: Int

    public init(configuration: Configuration = Configuration()) {
        self.configuration = configuration
        style = TextStyle(configuration)
        caret = CaretView(height: style.caretHeight)
        visibleLines = max(1, configuration.maxLines)
        container = NSTextContainer(
            size: NSSize(width: configuration.textWidth, height: .greatestFiniteMagnitude))
        storage.addLayoutManager(layoutManager)
        layoutManager.addTextContainer(container)
        layoutManager.usesFontLeading = false  // Keeps lineHeight exact for every font.
        container.lineFragmentPadding = 0
        container.widthTracksTextView = false
        textView = NSTextView(frame: .zero, textContainer: container)
        super.init()

        textView.textContainerInset = NSSize(width: Self.inset, height: Self.inset)
        textView.isHorizontallyResizable = false
        textView.isVerticallyResizable = false
        textView.drawsBackground = false
        textView.isRichText = false
        textView.allowsUndo = true
        textView.isContinuousSpellCheckingEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.defaultParagraphStyle = style.paragraph
        textView.insertionPointColor = .clear  // CaretView replaces the standard one.
        textView.delegate = self
        textView.addSubview(caret)

        scrollView.drawsBackground = false
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.scrollerStyle = .overlay
        scrollView.verticalScrollElasticity = .none
        scrollView.documentView = textView
        let content = NSView()
        content.wantsLayer = true
        content.layer?.mask = edgeFade
        content.addSubview(scrollView)
        edgeFade.colors = [NSColor.clear, .black, .black, .clear].map(\.cgColor)
        panel.contentView = content
        panel.delegate = self
        scrollCatcher.onScroll = { [weak self] in self?.scrollView.scrollWheel(with: $0) }
        scrollCatcher.onClick = { [weak self] in self?.hide() }
        applyColors(dark: true)
        updateLayout()
    }

    /// Starts typing with the first letter's bottom-left at `textStart`, given in
    /// screen coordinates.
    public func show(textStart: NSPoint) {
        guard let area = Self.visibleArea(around: textStart) else { return }
        textView.string = ""
        textView.undoManager?.removeAllActions()
        applyColors(
            dark: NSApp.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua)
        place(textStart: textStart, within: area)
        panel.makeKeyAndOrderFront(nil)
        panel.makeFirstResponder(textView)
        caret.restartBlinking()
    }

    /// Moves the open textbox. Cheap enough to call on every frame.
    public func move(textStart: NSPoint) {
        guard panel.isVisible, let area = Self.visibleArea(around: textStart) else { return }
        move(textStart: textStart, within: area)
        updateScrollCatcher()
    }

    func applyColors(dark: Bool) {
        textView.typingAttributes = style.attributes(dark: dark)
        caret.color = style.color(dark: dark)
        scrollView.scrollerKnobStyle = dark ? .light : .dark
    }

    public func hide() {
        guard panel.isVisible else { return }
        panel.orderOut(nil)
        scrollCatcher.orderOut(nil)
        onClose?()
    }

    // MARK: - Layout

    func place(textStart: NSPoint, within area: NSRect) {
        origin = origin(textStart: textStart, within: area)
        visibleLines = linesThatFit(in: area)
        updateLayout()
    }

    /// Only repositions the window, unless the room above it changed enough to show
    /// more or fewer lines.
    func move(textStart: NSPoint, within area: NSRect) {
        let newOrigin = origin(textStart: textStart, within: area)
        guard newOrigin != origin else { return }
        origin = newOrigin
        let lines = linesThatFit(in: area)
        guard lines != visibleLines else {
            panel.setFrameOrigin(newOrigin)
            return
        }
        // Someone reading earlier lines keeps their place; someone typing stays at the end.
        let wasTyping = textView.visibleRect.intersects(caret.frame)
        visibleLines = lines
        resize()
        if wasTyping { scrollToCaret() }
    }

    private func linesThatFit(in area: NSRect) -> Int {
        let room = area.maxY - origin.y - Self.inset * 2
        return max(1, min(configuration.maxLines, Int(room / configuration.lineHeight)))
    }

    /// The usable part of the screen at, or closest to, a point.
    private static func visibleArea(around point: NSPoint) -> NSRect? {
        func distance(_ frame: NSRect) -> Double {
            let x = max(frame.minX - point.x, 0, point.x - frame.maxX)
            let y = max(frame.minY - point.y, 0, point.y - frame.maxY)
            return x * x + y * y
        }
        return NSScreen.screens.min { distance($0.frame) < distance($1.frame) }?.visibleFrame
    }

    /// The text always stays ahead of the cursor, so it can't be hovered. While there is
    /// something to scroll, this puts an invisible window under the cursor instead.
    private func updateScrollCatcher() {
        if panel.isVisible, textView.frame.height > panel.frame.height {
            scrollCatcher.follow(NSEvent.mouseLocation)
        } else if scrollCatcher.isVisible {
            scrollCatcher.orderOut(nil)
        }
    }

    /// The window corner that puts the first letter's baseline at `textStart`, moved if
    /// needed to keep the text on screen with room for a few lines.
    func origin(textStart: NSPoint, within area: NSRect) -> NSPoint {
        let roomForLines = configuration.lineHeight * 3 + Self.inset * 2
        // Rounded to half points, a Retina pixel, like the image, so the two don't jitter.
        let x = ((textStart.x - Self.inset) * 2).rounded() / 2
        let y = ((textStart.y - Self.inset + style.font.descender.rounded()) * 2).rounded() / 2
        return NSPoint(
            x: max(area.minX, min(x, area.maxX - width)),
            y: max(area.minY, min(y, area.maxY - roomForLines)))
    }

    /// Resizes to fit the text, keeping the bottom line in place. Past the line limit
    /// the window stops growing and the text scrolls inside it.
    private func updateLayout() {
        resize()
        updateCaret()
        updateScrollCatcher()
    }

    private func resize() {
        layoutManager.ensureLayout(for: container)
        let used = layoutManager.usedRect(for: container).height.rounded(.up)
        let height = max(configuration.lineHeight, used) + Self.inset * 2
        let limit = Double(visibleLines) * configuration.lineHeight + Self.inset * 2
        panel.setFrame(
            NSRect(x: origin.x, y: origin.y, width: width, height: min(height, limit)),
            display: true)
        let visible = NSRect(x: 0, y: 0, width: width, height: min(height, limit))
        scrollView.frame = visible
        fadeEdges(of: visible)
        textView.frame = NSRect(x: 0, y: 0, width: width, height: height)
    }

    /// Hides bits of scrolled lines in the margin, without touching the lines in view.
    private func fadeEdges(of visible: NSRect) {
        let start = (Self.inset - 1) / visible.height
        let end = Self.inset / visible.height
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        edgeFade.frame = visible
        edgeFade.locations = [start, end, 1 - end, 1 - start].map { NSNumber(value: $0) }
        CATransaction.commit()
    }

    private func updateCaret() {
        let point = caretPoint()
        caret.setFrameOrigin(
            NSPoint(
                x: Self.inset + min(point.x, configuration.textWidth),
                y: Self.inset + point.y + style.caretTop))
        let isSelecting = textView.selectedRange().length > 0
        caret.isHidden = isSelecting
        guard !isSelecting else { return }
        caret.restartBlinking()
        scrollToCaret()
    }

    /// Brings the caret's whole line into view, including the space above and below it.
    private func scrollToCaret() {
        textView.scrollToVisible(
            NSRect(
                x: 0, y: caretPoint().y, width: 1,
                height: configuration.lineHeight + Self.inset * 2))
    }

    /// Where the next typed letter goes: the top-left of its spot in the text.
    private func caretPoint() -> NSPoint {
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

    // MARK: - Keyboard and focus

    public func textDidChange(_ notification: Notification) {
        updateLayout()
    }

    public func textViewDidChangeSelection(_ notification: Notification) {
        updateCaret()
    }

    public func textView(_ textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        switch selector {
        case #selector(NSResponder.insertNewline(_:)):
            let text = textView.string.trimmingCharacters(in: .whitespacesAndNewlines)
            hide()
            if !text.isEmpty { onSubmit?(text) }
            return true
        case #selector(NSResponder.cancelOperation(_:)):
            hide()
            return true
        default:
            return false
        }
    }

    public func windowDidResignKey(_ notification: Notification) {
        hide()
    }
}
