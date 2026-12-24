import AppKit

/// A conversation typed straight onto the screen, with no box around it. The line being
/// typed sits at the bottom, and everything before it moves up and scrolls.
///
/// The text can follow the cursor the whole time, or stay where it was opened.
@MainActor
public final class PromptBox: NSObject, NSTextViewDelegate, NSWindowDelegate {
    /// Room around the text for its glow.
    static let inset = 6.0
    static let scrollerWidth = 12.0

    /// Called with the question when Return is pressed. Not called for blank text. Follow
    /// with `appendAnswer` and then `finishAnswer`.
    public var onSubmit: ((String) -> Void)?
    /// Called when the attachment is dropped without being sent: by pressing Delete on an
    /// empty line, starting over or closing.
    public var onRemoveAttachment: (() -> Void)?
    /// Called when /settings is typed.
    public var onOpenSettings: (() -> Void)?
    /// Called when /usage is typed.
    public var onShowUsage: (() -> Void)?
    /// Called whenever the line being typed changes because of the user.
    public var onType: (() -> Void)?
    /// Called when Escape stops an answer.
    public var onStop: (() -> Void)?
    /// Called whenever the text disappears, even if the conversation is kept.
    public var onHide: (() -> Void)?
    /// Called when the conversation is forgotten: closed, or replaced by typing /new. The
    /// textbox is still visible after /new.
    public var onEnd: (() -> Void)?

    public var isVisible: Bool { panel.isVisible }
    public var isFocused: Bool { panel.isKeyWindow }
    public var hasConversation: Bool { !transcript.isEmpty }
    public private(set) var isAnswering = false

    /// A short line above the typing line, saying what will be sent along with the next
    /// question. Cleared once it's sent, or when the conversation is closed.
    public var attachment: String? {
        didSet {
            if attachment != oldValue { updateAttachment() }
        }
    }

    /// A short message in the same place when there is no attachment. It isn't sent, and
    /// goes away with the next question.
    public var notice: String? {
        didSet {
            if notice != oldValue { updateAttachment() }
        }
    }

    /// A remark above the typing line that isn't part of the conversation. Hidden while an
    /// answer arrives.
    public struct Remark: Equatable {
        public enum Tone { case normal, faded, warning }
        public var text: String
        public var tone: Tone

        public init(_ text: String, tone: Tone = .faded) {
            self.text = text
            self.tone = tone
        }
    }

    /// How much has been used.
    public var usage: Remark? {
        didSet {
            guard usage != oldValue else { return }
            keepingPlace { drawUsage() }
        }
    }

    private var attachmentText: String? { attachment ?? notice }

    /// Can be changed at any time. What's already on screen is redrawn to match.
    public var configuration: Configuration {
        didSet { applyConfiguration() }
    }
    private(set) var style: TextStyle
    /// Keeps the textbox on screen while another window of this app has the keyboard, even
    /// if there is no conversation yet.
    public var isPinned = false
    /// Whether `move` is being called to keep the text beside the cursor.
    public var isFollowing = false
    var width: Double { configuration.textWidth + Self.inset * 2 + Self.scrollerWidth }

    let panel = PromptPanel()
    let transcript: Transcript
    /// The line being typed.
    let textView: PixelTextView
    let caret: CaretView
    private let marker: PixelTextView
    let attachmentView: PixelTextView
    let usageView: PixelTextView
    private let status: StatusLine
    private let document = FlippedView()
    private let scrollView = NSScrollView()
    private let edgeFade = CAGradientLayer()
    private let scrollCatcher = ScrollCatcher()

    /// The bottom-left corner stays here while the text grows upward.
    private var origin = NSPoint.zero
    private var area = NSRect.infinite
    private var caretIsOn = true

    public init(configuration: Configuration = Configuration()) {
        self.configuration = configuration
        let style = TextStyle(configuration)
        self.style = style
        let width = configuration.textWidth
        transcript = Transcript(style: style, wrapWidth: width, inset: Self.inset)
        textView = PixelTextView(
            wrapWidth: width - style.indent, inset: Self.inset, editable: true)
        marker = PixelTextView(wrapWidth: style.indent, inset: Self.inset, editable: false)
        attachmentView = PixelTextView(wrapWidth: width, inset: Self.inset, editable: false)
        usageView = PixelTextView(wrapWidth: width, inset: Self.inset, editable: false)
        status = StatusLine(
            style: style, words: configuration.waitingWords, wrapWidth: width, inset: Self.inset)
        caret = CaretView(height: style.caretHeight)
        super.init()

        marker.isSelectable = false
        attachmentView.isSelectable = false
        usageView.isSelectable = false
        textView.defaultParagraphStyle = style.paragraph
        textView.delegate = self
        textView.addSubview(caret)
        // Typing after clicking the conversation goes to the typing line.
        transcript.view.onKeyDown = { [weak self] event in
            guard let self else { return }
            guard !isAnswering else { return }
            panel.makeFirstResponder(textView)
            textView.keyDown(with: event)
        }
        for view in [
            transcript.view, usageView, attachmentView, marker, textView, status.view,
        ] {
            document.addSubview(view)
        }

        scrollView.drawsBackground = false
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.scrollerStyle = .overlay
        scrollView.verticalScrollElasticity = .none
        scrollView.documentView = document
        scrollView.contentView.postsBoundsChangedNotifications = true
        NotificationCenter.default.addObserver(
            self, selector: #selector(didScroll), name: NSView.boundsDidChangeNotification,
            object: scrollView.contentView)

        let content = NSView()
        content.wantsLayer = true
        content.layer?.mask = edgeFade
        content.addSubview(scrollView)
        edgeFade.colors = [NSColor.clear, .black, .black, .clear].map(\.cgColor)
        panel.contentView = content
        panel.delegate = self
        panel.onKey = { [weak self] in self?.handle($0) ?? false }
        panel.onCopyWithoutSelection = { [weak self] in self?.copyLatestAnswer() ?? false }

        scrollCatcher.onScroll = { [weak self] in self?.scrollView.scrollWheel(with: $0) }
        scrollCatcher.onClick = { [weak self] in self?.clickedElsewhere() }
        applyColors()
        updateLayout()
    }

    // MARK: - Showing and hiding

    /// Starts typing with the first letter's bottom-left at `textStart`, given in
    /// screen coordinates. A hidden conversation comes back as it was. Pass `following`
    /// when `move` will be called to keep the text beside the cursor.
    public func show(textStart: NSPoint, following: Bool = false) {
        guard let area = Self.visibleArea(around: textStart) else { return }
        isFollowing = following
        if !hasConversation { clearTyping() }
        place(textStart: textStart, within: area)
        focus()
    }

    /// Gives the keyboard to the textbox.
    public func focus() {
        panel.makeKeyAndOrderFront(nil)
        panel.makeFirstResponder(isAnswering ? nil : textView)
        caretIsOn = true
        updateCaret()
    }

    /// Moves the open textbox. Cheap enough to call on every frame.
    public func move(textStart: NSPoint) {
        guard panel.isVisible, let area = Self.visibleArea(around: textStart) else { return }
        move(textStart: textStart, within: area)
        updateScrollCatcher()
    }

    /// Hides the text and keeps any conversation.
    public func hide() {
        guard panel.isVisible else { return }
        panel.orderOut(nil)
        scrollCatcher.orderOut(nil)
        onHide?()
    }

    /// Hides the text and forgets the conversation.
    public func close() {
        hide()
        removeAttachment()
        forgetConversation()
    }

    /// Forgets the conversation and stays open for a new one.
    private func startNewConversation() {
        removeAttachment()
        forgetConversation()
        clearTyping()
        updateLayout()
        // An answer in progress had taken the keyboard away from the typing line.
        if panel.isKeyWindow { panel.makeFirstResponder(textView) }
    }

    private func forgetConversation() {
        guard hasConversation else { return }
        endAnswer()
        transcript.clear()
        clearTyping()
        updateLayout()
        onEnd?()
    }

    /// Gives the keyboard back to the app in use, keeping any conversation on screen.
    private func clickedElsewhere() {
        guard hasConversation || isPinned else { return hide() }
        panel.orderOut(nil)
        scrollCatcher.orderOut(nil)
        panel.orderFrontRegardless()
    }

    /// Types a key that was pressed somewhere else, as if it had been pressed here.
    public func type(_ event: NSEvent) {
        guard !isAnswering else { return }
        panel.makeFirstResponder(textView)
        textView.keyDown(with: event)
    }

    /// Slides the text left if it's covering, or covered by, something else on screen.
    public func moveAside(from other: NSRect) {
        guard panel.isVisible, panel.frame.intersects(other) else { return }
        origin.x = max(area.minX, other.minX - width - Self.inset)
        resize()
    }

    private func clearTyping() {
        textView.string = ""
        colorTyping()
        textView.undoManager?.removeAllActions()
    }

    private func applyConfiguration() {
        style = TextStyle(configuration)
        let width = configuration.textWidth
        transcript.view.wrapWidth = width
        attachmentView.wrapWidth = width
        usageView.wrapWidth = width
        status.view.wrapWidth = width
        marker.wrapWidth = style.indent
        textView.wrapWidth = width - style.indent
        textView.defaultParagraphStyle = style.paragraph
        caret.setFrameSize(NSSize(width: caret.frame.width, height: style.caretHeight))
        transcript.use(style: style)
        status.use(style: style, words: configuration.waitingWords)
        applyColors()
        textView.textStorage?.setAttributes(
            style.attributes, range: NSRange(location: 0, length: textView.string.utf16.count))
        colorTyping()
        updateLayout()
        scrollToEnd()
    }

    /// Shows a command in its own color, so it's clear it won't be sent as a question.
    private func colorTyping() {
        let color = Command(textView.string) == nil ? style.color : configuration.commandColor
        textView.textStorage?.addAttribute(
            .foregroundColor, value: color,
            range: NSRange(location: 0, length: textView.string.utf16.count))
        // Otherwise the next letter would copy the color of the one before it.
        textView.typingAttributes = style.attributes
    }

    private func applyColors() {
        let attributes = style.attributes
        textView.typingAttributes = attributes
        var dimmed = attributes
        dimmed[.foregroundColor] = style.dimmed
        marker.show(NSAttributedString(string: configuration.questionMarker, attributes: dimmed))
        drawAttachment()
        drawUsage()
        caret.color = style.color
        scrollView.scrollerKnobStyle = style.color.isBright ? .light : .dark
    }

    private func removeAttachment() {
        guard attachment != nil else { return }
        attachment = nil
        onRemoveAttachment?()
    }

    private func updateAttachment() {
        drawAttachment()
        updateLayout()
        scrollToEnd()
    }

    private func drawAttachment() {
        var attributes = style.attributes
        attributes[.foregroundColor] =
            attachment == nil ? style.accent : style.dimmed
        attributes[.paragraphStyle] = style.markedParagraph
        let line = attachmentText.map {
            configuration.attachmentMarker + "\t" + style.drawable($0)
        }
        attachmentView.show(NSAttributedString(string: line ?? "", attributes: attributes))
    }

    private func drawUsage() {
        var attributes = style.attributes
        attributes[.paragraphStyle] = style.indentedParagraph
        attributes[.foregroundColor] =
            switch usage?.tone {
            case .warning: configuration.warningColor
            case .faded: style.dimmed
            case .normal, nil: style.color
            }
        usageView.show(
            NSAttributedString(string: style.drawable(usage?.text ?? ""), attributes: attributes))
    }

    // MARK: - Conversation

    private func submit() {
        let question = textView.string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !isAnswering else { return }
        guard !question.isEmpty else {
            if !hasConversation { hide() }
            return
        }
        switch Command(question) {
        case .new: return startNewConversation()
        case .exit: return close()
        case .settings:
            clearTyping()
            updateLayout()
            onOpenSettings?()
            return
        case .usage:
            clearTyping()
            updateLayout()
            onShowUsage?()
            return
        case nil: break
        }
        clearTyping()
        if let attachment { transcript.addAttachment(attachment) }
        attachment = nil
        notice = nil
        transcript.addQuestion(question)
        isAnswering = true
        status.start()
        panel.makeFirstResponder(nil)
        updateLayout()
        scrollToEnd()
        onSubmit?(question)
    }

    /// Adds the next piece of the answer.
    public func appendAnswer(_ piece: String) {
        guard isAnswering else { return }
        keepingPlace { transcript.addAnswer(piece) }
    }

    /// Ends the answer and lets the user type again. A note explains anything unusual.
    public func finishAnswer(note: String? = nil) {
        guard isAnswering else { return }
        keepingPlace {
            if let note { transcript.addNote(note) }
            endAnswer()
        }
        if !(panel.firstResponder is PixelTextView) {
            panel.makeFirstResponder(textView)
        }
    }

    private func endAnswer() {
        isAnswering = false
        status.stop()
    }

    private func escape() {
        guard isAnswering else { return close() }
        finishAnswer(note: "Stopped")
        onStop?()
    }

    private func copyLatestAnswer() -> Bool {
        guard !transcript.latestAnswer.isEmpty else { return false }
        NSPasteboard.general.clearContents()
        return NSPasteboard.general.setString(transcript.latestAnswer, forType: .string)
    }

    // MARK: - Position

    func place(textStart: NSPoint, within area: NSRect) {
        self.area = area
        origin = origin(textStart: textStart, within: area)
        updateLayout()
        scrollToEnd()
    }

    /// Only repositions the window, unless the room above it changed enough to show
    /// more or fewer lines.
    func move(textStart: NSPoint, within area: NSRect) {
        let newOrigin = origin(textStart: textStart, within: area)
        guard newOrigin != origin || area != self.area else { return }
        // Someone reading earlier lines keeps their place; someone typing stays at the end.
        let wasAtEnd = isAtEnd
        origin = newOrigin
        self.area = area
        guard windowFrame().size != panel.frame.size else {
            panel.setFrameOrigin(newOrigin)
            return
        }
        resize()
        if wasAtEnd { scrollToEnd() }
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

    /// The usable part of the screen at, or closest to, a point.
    private static func visibleArea(around point: NSPoint) -> NSRect? {
        func distance(_ frame: NSRect) -> Double {
            let x = max(frame.minX - point.x, 0, point.x - frame.maxX)
            let y = max(frame.minY - point.y, 0, point.y - frame.maxY)
            return x * x + y * y
        }
        return NSScreen.screens.min { distance($0.frame) < distance($1.frame) }?.visibleFrame
    }

    // MARK: - Layout

    private func updateLayout() {
        resize()
        updateCaret()
        updateScrollCatcher()
    }

    /// Height of everything, including what is scrolled out of view.
    private var documentHeight: Double {
        let typing = isAnswering ? 0 : textView.textHeight
        return typingTop + max(configuration.lineHeight, typing) + Self.inset * 2
    }

    private var transcriptHeight: Double { transcript.isEmpty ? 0 : transcript.view.textHeight }

    /// Where the line being typed starts.
    private var typingTop: Double {
        attachmentTop + (attachmentText == nil ? 0 : attachmentView.textHeight)
    }

    private var attachmentTop: Double {
        transcriptHeight + (usage == nil || isAnswering ? 0 : usageView.textHeight)
    }

    /// Grows upward from the origin until the line limit, then stops and scrolls.
    private func windowFrame() -> NSRect {
        func height(lines: Int) -> Double {
            Double(lines) * configuration.lineHeight + Self.inset * 2
        }
        // Capped first: before the first placement the area is too large for a whole number.
        let room = Int(
            min(
                (area.maxY - origin.y - Self.inset * 2) / configuration.lineHeight,
                Double(configuration.maxLines)))
        var y = origin.y
        var limit = height(lines: max(1, min(configuration.maxLines, room)))
        if hasConversation, !isFollowing, documentHeight > limit {
            // Near the top of the screen, make room for an answer by growing down as well.
            // Text that follows the cursor can't, as it would cover the cursor.
            limit = height(lines: max(1, configuration.maxLines))
            y = max(area.minY, min(y, area.maxY - min(documentHeight, limit)))
        }
        return NSRect(x: origin.x, y: y, width: width, height: min(documentHeight, limit))
    }

    private func resize() {
        let frame = windowFrame()
        let visible = NSRect(origin: .zero, size: frame.size)
        panel.setFrame(frame, display: true)
        scrollView.frame = visible

        let line = configuration.lineHeight + Self.inset * 2
        let bottom = typingTop
        let textWidth = configuration.textWidth + Self.inset * 2
        document.frame = NSRect(x: 0, y: 0, width: width, height: documentHeight)
        // Frames overlap by the inset, which only holds glow, so lines stay evenly spaced.
        transcript.view.frame = NSRect(
            x: 0, y: 0, width: textWidth, height: transcriptHeight + Self.inset * 2)
        attachmentView.frame = NSRect(
            x: 0, y: attachmentTop, width: textWidth,
            height: bottom - attachmentTop + Self.inset * 2)
        usageView.frame = NSRect(
            x: 0, y: transcriptHeight, width: textWidth,
            height: attachmentTop - transcriptHeight + Self.inset * 2)
        usageView.isHidden = usage == nil || isAnswering
        attachmentView.isHidden = attachmentText == nil
        marker.frame = NSRect(
            x: 0, y: bottom, width: style.indent + Self.inset * 2, height: line)
        textView.frame = NSRect(
            x: style.indent, y: bottom, width: textWidth - style.indent,
            height: documentHeight - bottom)
        status.view.frame = NSRect(x: 0, y: bottom, width: textWidth, height: line)
        transcript.view.isHidden = transcript.isEmpty
        marker.isHidden = isAnswering
        textView.isHidden = isAnswering
        fadeEdges()
    }

    // MARK: - Scrolling

    private var isAtEnd: Bool {
        scrollView.contentView.bounds.maxY >= document.frame.height - configuration.lineHeight / 2
    }

    private func scrollToEnd() {
        document.scroll(
            NSPoint(x: 0, y: max(0, document.frame.height - scrollView.contentView.bounds.height)))
    }

    /// Follows new text, unless the user has scrolled up to read something.
    private func keepingPlace(_ change: () -> Void) {
        let wasAtEnd = isAtEnd
        change()
        updateLayout()
        if wasAtEnd { scrollToEnd() }
    }

    @objc private func didScroll() {
        fadeEdges()
    }

    /// Fades an edge when there is more to see past it. Otherwise only trims the margin.
    private func fadeEdges() {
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
    private func updateScrollCatcher() {
        if panel.isVisible, panel.isKeyWindow, isFollowing || !hasConversation,
            document.frame.height > panel.frame.height
        {
            scrollCatcher.follow(NSEvent.mouseLocation)
        } else if scrollCatcher.isVisible {
            scrollCatcher.orderOut(nil)
        }
    }

    // MARK: - Typing cursor

    private func updateCaret() {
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
    private func scrollToCaret() {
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

    // MARK: - Keyboard and focus

    /// Does what a key is set to do. Returns false if it isn't one of the textbox's keys.
    private func handle(_ event: NSEvent) -> Bool {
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
