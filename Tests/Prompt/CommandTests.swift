import AppKit
import Testing

@testable import Prompt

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

@MainActor @Test func exitClosesTheTextboxAndQuits() throws {
    _ = NSApplication.shared
    let screen = try #require(NSScreen.screens.first).visibleFrame
    let start = NSPoint(x: screen.midX, y: screen.midY)
    let box = PromptBox()
    var questions = 0
    var ends = 0
    box.onSubmit = { _ in questions += 1 }
    box.onEnd = { ends += 1 }
    var exits = 0
    box.onExit = {
        exits += 1
        #expect(!box.isVisible && !box.hasConversation)
    }

    box.show(textStart: start)
    submit("/exit", to: box)
    #expect(!box.isVisible && ends == 0 && questions == 0 && exits == 1)

    box.show(textStart: start)
    #expect(box.textView.string.isEmpty)
    submit("hello", to: box)
    box.finishAnswer()
    submit("/exit", to: box)
    #expect(!box.isVisible && !box.hasConversation)
    #expect(ends == 1 && questions == 1 && exits == 2)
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

@MainActor @Test func agentsIsACommandAndNotAQuestion() {
    let box = makeBox()
    var questions = 0
    var shown = 0
    box.onSubmit = { _ in questions += 1 }
    box.onShowAgents = { shown += 1 }
    submit("/agents", to: box)
    #expect(shown == 1 && questions == 0)
    #expect(box.textView.string.isEmpty && !box.hasConversation)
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
