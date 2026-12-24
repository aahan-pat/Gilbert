import AppKit
import Testing

@testable import PromptBox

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

@MainActor @Test func returnSubmitsTrimmedTextButNotBlanks() {
    _ = NSApplication.shared
    let box = PromptBox()
    var submitted: [String] = []
    box.onSubmit = { submitted.append($0) }
    for text in ["  hello  ", "   "] {
        box.textView.string = text
        box.textView.doCommand(by: #selector(NSResponder.insertNewline(_:)))
    }
    #expect(submitted == ["hello"])
    #expect(box.panel.canBecomeKey)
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

@MainActor @Test func attachmentsCanBeRemoved() {
    let box = makeBox()
    var removed = 0
    box.onRemoveAttachment = { removed += 1 }
    func delete() { box.textView.doCommand(by: #selector(NSResponder.deleteBackward(_:))) }

    box.attachment = "text"
    type("a", into: box)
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
