import AppKit
import Carbon.HIToolbox
import Testing

@testable import PromptBox

private let area = NSRect(x: 0, y: 0, width: 1500, height: 900)

@MainActor private func makeBox(textStart: NSPoint = NSPoint(x: 500, y: 300)) -> PromptBox {
    _ = NSApplication.shared
    let box = PromptBox()
    box.place(textStart: textStart, within: area)
    return box
}

@MainActor private func submit(_ text: String, to box: PromptBox) {
    box.textView.insertText(text, replacementRange: NSRange(location: NSNotFound, length: 0))
    box.textView.doCommand(by: #selector(NSResponder.insertNewline(_:)))
}

@MainActor private func pressEscape(in box: PromptBox) {
    box.textView.doCommand(by: #selector(NSResponder.cancelOperation(_:)))
}

@MainActor @Test func showsTheQuestionAndAnswer() {
    let box = makeBox()
    submit("hello", to: box)
    #expect(box.isAnswering)
    for piece in ["\n", "Hi ", "there.\n\n", "Bye."] { box.appendAnswer(piece) }
    box.finishAnswer()
    #expect(!box.isAnswering)
    #expect(box.transcript.view.string == ">\thello\n*\tHi there.\n\nBye.")
    #expect(box.transcript.latestAnswer == "Hi there.\n\nBye.")
}

@MainActor @Test func conversationFollowsTheCursor() throws {
    _ = NSApplication.shared
    let screen = try #require(NSScreen.screens.first).visibleFrame
    let start = NSPoint(x: screen.midX, y: screen.midY)
    let box = PromptBox()
    box.show(textStart: start, following: true)
    defer { box.close() }

    func expectToFollow(_ comment: Comment) {
        let before = box.panel.frame
        box.move(textStart: NSPoint(x: start.x + 40, y: start.y - 30))
        #expect(box.panel.frame == before.offsetBy(dx: 40, dy: -30), comment)
        box.move(textStart: start)
    }
    submit("hello", to: box)
    expectToFollow("while waiting")
    box.appendAnswer("An answer ")
    expectToFollow("while answering")
    box.finishAnswer()
    expectToFollow("after the answer")
}

@MainActor @Test func returnDoesNothingWhileAnswering() {
    let box = makeBox()
    var questions = 0
    box.onSubmit = { _ in questions += 1 }
    submit("one", to: box)
    submit("two", to: box)
    #expect(questions == 1)
    box.finishAnswer()
    submit("", to: box)
    #expect(questions == 2)  // "two" was still there, waiting to be sent.
}

@MainActor @Test func escapeStopsThenCloses() {
    let box = makeBox()
    var stops = 0
    var ends = 0
    box.onStop = { stops += 1 }
    box.onEnd = { ends += 1 }
    submit("hello", to: box)
    box.appendAnswer("Partial")

    pressEscape(in: box)
    #expect(stops == 1 && ends == 0)
    #expect(!box.isAnswering && box.hasConversation)
    box.appendAnswer("too late")
    #expect(box.transcript.latestAnswer == "Partial")

    pressEscape(in: box)
    #expect(stops == 1 && ends == 1)
    #expect(!box.hasConversation)
}

@MainActor @Test func newStartsANewConversationAndStaysOpen() throws {
    _ = NSApplication.shared
    let screen = try #require(NSScreen.screens.first).visibleFrame
    let box = PromptBox()
    var questions: [String] = []
    var ends = 0
    box.onSubmit = { questions.append($0) }
    box.onEnd = {
        ends += 1
        #expect(box.isVisible)
    }
    box.show(textStart: NSPoint(x: screen.midX, y: screen.midY))
    defer {
        box.onEnd = nil
        box.close()
    }
    let emptyHeight = box.panel.frame.height
    submit("/new", to: box)
    #expect(ends == 0 && box.isVisible && box.textView.string.isEmpty)

    submit("hello", to: box)
    box.appendAnswer("Hi")
    box.finishAnswer()
    submit(" /New ", to: box)
    #expect(ends == 1 && box.isVisible)
    #expect(!box.hasConversation && !box.isAnswering && box.textView.string.isEmpty)
    #expect(box.panel.frame.height == emptyHeight)

    submit("/news today?", to: box)
    #expect(questions == ["hello", "/news today?"])
}

@MainActor @Test func exitClosesTheTextbox() throws {
    _ = NSApplication.shared
    let screen = try #require(NSScreen.screens.first).visibleFrame
    let start = NSPoint(x: screen.midX, y: screen.midY)
    let box = PromptBox()
    var questions = 0
    var ends = 0
    box.onSubmit = { _ in questions += 1 }
    box.onEnd = { ends += 1 }

    box.show(textStart: start)
    submit("/exit", to: box)
    #expect(!box.isVisible && ends == 0 && questions == 0)

    box.show(textStart: start)
    #expect(box.textView.string.isEmpty)
    submit("hello", to: box)
    box.finishAnswer()
    submit("/exit", to: box)
    #expect(!box.isVisible && !box.hasConversation)
    #expect(ends == 1 && questions == 1)
}

@MainActor @Test func attachmentsAppearAboveTheQuestionThenJoinTheConversation() {
    let box = makeBox()
    let height = box.panel.frame.height
    box.attachment = "\"some text\""
    #expect(Double(box.panel.frame.height - height) == box.configuration.lineHeight)
    #expect(box.attachmentView.string == "+\t\"some text\"")
    #expect(box.attachmentView.frame.minY < box.textView.frame.minY)
    #expect(!box.hasConversation)

    submit("explain", to: box)
    #expect(box.attachment == nil && box.attachmentView.isHidden)
    #expect(box.transcript.view.string == "+\t\"some text\"\n>\texplain")
}

@MainActor @Test func noticesAreShownButNotKept() {
    let box = makeBox()
    box.notice = "a problem"
    #expect(box.attachmentView.string == "+\ta problem" && !box.attachmentView.isHidden)
    submit("hello", to: box)
    #expect(box.notice == nil && box.attachmentView.isHidden)
    #expect(box.transcript.view.string == ">\thello")
}

@MainActor @Test func usageIsShownAboveTheTypingLineExceptWhileAnswering() {
    let box = makeBox()
    var shown = 0
    box.onShowUsage = { shown += 1 }
    let line = box.configuration.lineHeight
    let height = Double(box.panel.frame.height)
    box.usage = .init("5h 9%")
    box.attachment = "text"
    #expect(Double(box.panel.frame.height) == height + line * 2)
    #expect(box.usageView.frame.minY < box.attachmentView.frame.minY)
    #expect(box.attachmentView.frame.minY < box.textView.frame.minY)

    submit("/usage", to: box)
    #expect(shown == 1 && !box.isAnswering && box.attachment != nil)
    box.usage = .init("one\ntwo", tone: .normal)
    #expect(Double(box.panel.frame.height) == height + line * 3)

    submit("hello", to: box)
    #expect(box.usageView.isHidden)
    #expect(Double(box.panel.frame.height) == height + line * 2)  // Attachment, question.
    box.finishAnswer()
    #expect(!box.usageView.isHidden)
    #expect(!box.transcript.view.string.contains("one"))
}

@MainActor @Test func attachmentsCanBeRemoved() {
    let box = makeBox()
    var removed = 0
    box.onRemoveAttachment = { removed += 1 }
    func delete() { box.textView.doCommand(by: #selector(NSResponder.deleteBackward(_:))) }

    box.attachment = "text"
    box.textView.insertText("a", replacementRange: NSRange(location: NSNotFound, length: 0))
    delete()
    #expect(box.attachment != nil && removed == 0)  // Only deleted the letter.
    delete()
    #expect(box.attachment == nil && removed == 1)

    for command in ["/new", "/exit"] {
        box.attachment = "text"
        submit(command, to: box)
        #expect(box.attachment == nil)
    }
    #expect(removed == 3)  // The app must know, or it would still send the text.
}

@MainActor @Test func changingTheLookKeepsTheConversation() throws {
    let box = makeBox()
    box.attachment = "text"
    submit("hello", to: box)
    for piece in ["\nHi ", "there.\n\n", "Bye."] { box.appendAnswer(piece) }
    box.finishAnswer(note: "Stopped")
    box.textView.insertText("typing", replacementRange: NSRange(location: NSNotFound, length: 0))
    let text = box.transcript.view.string

    box.configuration.fontSize = 30
    box.configuration.textWidth = 200
    #expect(box.transcript.view.string == text)
    #expect(box.transcript.latestAnswer == "Hi there.\n\nBye.")
    #expect(box.textView.string == "typing")
    #expect(box.panel.frame.width == box.width && box.width < 230)
    for view in [box.transcript.view, box.textView] {
        let font = view.textStorage?.attribute(.font, at: 0, effectiveRange: nil) as? NSFont
        #expect(font?.pointSize == 30)
    }
    box.configuration.answerMarker = "@"
    #expect(box.transcript.view.string.contains("@\tHi there."))
}

@MainActor @Test func settingsIsACommandAndNotAQuestion() {
    let box = makeBox()
    var questions = 0
    var opened = 0
    var typed = 0
    box.onSubmit = { _ in questions += 1 }
    box.onOpenSettings = { opened += 1 }
    box.onType = { typed += 1 }
    submit("/settings", to: box)
    #expect(opened == 1 && questions == 0 && typed == 1)
    #expect(box.textView.string.isEmpty && !box.hasConversation)
}

@MainActor @Test func longAnswersScrollAndKeepTheReadersPlace() {
    let box = makeBox()
    submit("hello", to: box)
    box.appendAnswer(String(repeating: "lots of words ", count: 100))
    let limit =
        Double(box.configuration.maxLines) * box.configuration.lineHeight + PromptBox.inset * 2
    #expect(Double(box.panel.frame.height) == limit)
    #expect(box.transcript.view.visibleRect.minY > 0)  // Followed the new text.

    box.transcript.view.scroll(.zero)
    box.appendAnswer(String(repeating: "even more words ", count: 50))
    #expect(box.transcript.view.visibleRect.minY == 0)
}

@MainActor @Test func answersNearTheTopOfTheScreenGetFullHeight() {
    let box = makeBox(textStart: NSPoint(x: 500, y: 870))
    submit("hello", to: box)
    box.appendAnswer(String(repeating: "lots of words ", count: 100))
    let limit =
        Double(box.configuration.maxLines) * box.configuration.lineHeight + PromptBox.inset * 2
    #expect(Double(box.panel.frame.height) == limit)
    #expect(area.contains(box.panel.frame))
}

@MainActor @Test func swapsOnlyCharactersTheFontLacks() {
    let fonts = URL(filePath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appending(path: "Sources/CursorOverlayDemo/Resources/font")
    PromptBox.loadFonts(from: fonts)
    var configuration = PromptBox.Configuration()
    #expect(TextStyle(configuration).drawable("it’s — ok") == "it’s — ok")
    configuration.fontName = "m5x7"
    #expect(TextStyle(configuration).drawable("it’s — ok…") == "it's - ok...")
}

@MainActor @Test func usesTheConfiguredColorsAndMarkers() {
    _ = NSApplication.shared
    var configuration = PromptBox.Configuration()
    configuration.accentColor = .green
    configuration.questionMarker = "Q:"
    configuration.answerMarker = "A:"
    configuration.waitingMarkers = []
    let box = PromptBox(configuration: configuration)
    box.place(textStart: NSPoint(x: 500, y: 300), within: area)
    submit("hello", to: box)
    box.appendAnswer("Hi")
    let text = box.transcript.view.string as NSString
    #expect(text == "Q:\thello\nA:\tHi")
    let color = box.transcript.view.textStorage?.attribute(
        .foregroundColor, at: text.range(of: "A:").location, effectiveRange: nil)
    #expect(color as? NSColor == .green)
}

@MainActor @Test func commandsHaveTheirOwnColorWhileTyped() {
    _ = NSApplication.shared
    var configuration = PromptBox.Configuration()
    configuration.textColor = .white
    configuration.commandColor = .blue
    let box = PromptBox(configuration: configuration)
    box.place(textStart: NSPoint(x: 500, y: 300), within: area)

    /// The color of all the typed text, or nil if it's mixed.
    func color(typing text: String) -> NSColor? {
        for letter in text {
            box.textView.insertText(
                String(letter), replacementRange: NSRange(location: NSNotFound, length: 0))
        }
        var range = NSRange()
        let all = NSRange(location: 0, length: box.textView.string.utf16.count)
        let color = box.textView.textStorage?.attribute(
            .foregroundColor, at: 0, longestEffectiveRange: &range, in: all)
        return range == all ? color as? NSColor : nil
    }
    #expect(color(typing: "/setting") == .white)
    #expect(color(typing: "s") == .blue)
    #expect(color(typing: " please") == .white)
    box.textView.selectAll(nil)
    #expect(color(typing: "/NEW") == .blue)
    box.configuration.commandColor = .green
    #expect(color(typing: " ") == .green)

    box.textView.doCommand(by: #selector(NSResponder.insertNewline(_:)))
    #expect(box.textView.string.isEmpty)
    #expect(color(typing: "hello") == .white)
}

@MainActor @Test func glowContrastsWithTheText() {
    func glow(_ color: NSColor) -> NSColor? {
        var configuration = PromptBox.Configuration()
        configuration.textColor = color
        return (TextStyle(configuration).attributes[.shadow] as? NSShadow)?.shadowColor
    }
    #expect(glow(.white)?.isBright == false)
    #expect(glow(.black)?.isBright == true)
}

@MainActor private func press(
    _ characters: String, code: Int, _ modifiers: NSEvent.ModifierFlags = [], in box: PromptBox
) {
    let event = NSEvent.keyEvent(
        with: .keyDown, location: .zero, modifierFlags: modifiers, timestamp: 0,
        windowNumber: box.panel.windowNumber, context: nil, characters: characters,
        charactersIgnoringModifiers: characters, isARepeat: false, keyCode: UInt16(code))!
    // As macOS does it: keys with Command go this way first.
    if modifiers.contains(.command), box.panel.performKeyEquivalent(with: event) { return }
    box.panel.sendEvent(event)
}

@MainActor @Test func keysCanBeChanged() throws {
    _ = NSApplication.shared
    let screen = try #require(NSScreen.screens.first).visibleFrame
    let box = PromptBox()
    var questions: [String] = []
    var (stops, ends, opened) = (0, 0, 0)
    box.onSubmit = { questions.append($0) }
    box.onStop = { stops += 1 }
    box.onEnd = { ends += 1 }
    box.onOpenSettings = { opened += 1 }
    box.show(textStart: NSPoint(x: screen.midX, y: screen.midY))
    defer { box.close() }
    func type(_ text: String) {
        box.textView.insertText(
            text, replacementRange: NSRange(location: NSNotFound, length: 0))
    }

    type("one")
    press("\r", code: kVK_Return, in: box)
    #expect(questions == ["one"])
    press("\u{1B}", code: kVK_Escape, in: box)
    #expect(stops == 1 && box.isVisible)

    box.configuration.keys.send = Shortcut("command+return")
    box.configuration.keys.close = Shortcut("control+w")
    box.configuration.keys.newConversation = Shortcut("command+n")
    box.configuration.keys.settings = Shortcut("command+,")
    type("two")
    press("\r", code: kVK_Return, in: box)
    type("lines")
    #expect(questions == ["one"] && box.textView.string == "two\nlines")
    press("\r", code: kVK_Return, .command, in: box)
    #expect(questions == ["one", "two\nlines"] && box.isAnswering)

    press("\u{1B}", code: kVK_Escape, in: box)
    #expect(box.isAnswering && stops == 1)
    press(",", code: kVK_ANSI_Comma, .command, in: box)
    #expect(opened == 1)
    press("n", code: kVK_ANSI_N, .command, in: box)
    #expect(ends == 1 && !box.isAnswering && !box.hasConversation && box.isVisible)
    #expect(box.panel.firstResponder === box.textView)
    press("w", code: kVK_ANSI_W, .control, in: box)
    #expect(!box.isVisible)
}
