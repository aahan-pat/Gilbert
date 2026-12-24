import AppKit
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
    configuration.darkModeAccentColor = .green
    configuration.lightModeAccentColor = .blue
    configuration.questionMarker = "Q:"
    configuration.answerMarker = "A:"
    configuration.waitingMarkers = []
    for (dark, accent) in [(true, NSColor.green), (false, NSColor.blue)] {
        let box = PromptBox(configuration: configuration)
        box.applyColors(dark: dark)
        box.place(textStart: NSPoint(x: 500, y: 300), within: area)
        submit("hello", to: box)
        box.appendAnswer("Hi")
        let text = box.transcript.view.string as NSString
        #expect(text == "Q:\thello\nA:\tHi")
        let color = box.transcript.view.textStorage?.attribute(
            .foregroundColor, at: text.range(of: "A:").location, effectiveRange: nil)
        #expect(color as? NSColor == accent)
    }
}
