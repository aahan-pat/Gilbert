import AppKit

/// A conversation typed straight onto the screen, with no box around it. The line being
/// typed sits at the bottom, and everything before it moves up and scrolls.
///
/// The text can follow the cursor the whole time, or stay where it was opened.
@MainActor
public final class PromptBox: NSObject {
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
    /// Called when /exit is typed, after closing. The app should quit.
    public var onExit: (() -> Void)?
    /// Called when /usage is typed.
    public var onShowUsage: (() -> Void)?
    /// Called when /agents is typed.
    public var onShowAgents: (() -> Void)?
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

    /// How much has been used, or whatever else was asked for with a command.
    public var usage: Remark? {
        didSet {
            guard usage != oldValue else { return }
            keepingPlace { drawUsage() }
        }
    }

    var attachmentText: String? { attachment ?? notice }

    /// Can be changed at any time. What's already on screen is redrawn to match.
    public var configuration: Configuration {
        didSet { applyConfiguration() }
    }
    var style: TextStyle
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
    let marker: PixelTextView
    let attachmentView: PixelTextView
    let usageView: PixelTextView
    let status: StatusLine
    let document = FlippedView()
    let scrollView = NSScrollView()
    let edgeFade = CAGradientLayer()
    let scrollCatcher = ScrollCatcher()

    /// The bottom-left corner stays here while the text grows upward.
    var origin = NSPoint.zero
    var area = NSRect.infinite
    var caretIsOn = true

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
    func startNewConversation() {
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

    func removeAttachment() {
        guard attachment != nil else { return }
        attachment = nil
        onRemoveAttachment?()
    }

    // MARK: - Conversation

    func submit() {
        let question = textView.string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !isAnswering else { return }
        guard !question.isEmpty else {
            if !hasConversation { hide() }
            return
        }
        switch Command(question) {
        case .new: return startNewConversation()
        case .exit:
            close()
            onExit?()
            return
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
        case .agents:
            clearTyping()
            updateLayout()
            onShowAgents?()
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

    func escape() {
        guard isAnswering else { return close() }
        finishAnswer(note: "Stopped")
        onStop?()
    }

    private func copyLatestAnswer() -> Bool {
        guard !transcript.latestAnswer.isEmpty else { return false }
        NSPasteboard.general.clearContents()
        return NSPasteboard.general.setString(transcript.latestAnswer, forType: .string)
    }
}
