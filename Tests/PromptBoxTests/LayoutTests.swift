import AppKit
import Testing

@testable import PromptBox

@MainActor @Test func staysOnScreenInCorners() {
    _ = NSApplication.shared
    let box = PromptBox()
    for start in [NSPoint(x: -20, y: -20), NSPoint(x: 1490, y: 0), NSPoint(x: 1490, y: 890)] {
        let origin = box.origin(textStart: start, within: area)
        let firstLine = NSRect(origin: origin, size: NSSize(width: box.width, height: 34))
        #expect(area.contains(firstLine))
    }
}

@MainActor @Test func wrapsAndGrowsUpward() {
    _ = NSApplication.shared
    let box = PromptBox()
    box.place(textStart: NSPoint(x: 500, y: 500), within: area)
    let empty = box.panel.frame

    type("one two three four five six seven eight nine ten", into: box)
    let wrapped = box.panel.frame
    #expect(Double(wrapped.height - empty.height) == box.configuration.lineHeight)
    #expect(wrapped.origin == empty.origin)
    #expect(wrapped.width == empty.width)
}

@MainActor @Test func longTextScrollsInsteadOfGrowing() {
    _ = NSApplication.shared
    let box = PromptBox()
    box.place(textStart: NSPoint(x: 500, y: 500), within: area)
    type(String(repeating: "lots of words ", count: 200), into: box)

    let limit = Double(box.configuration.maxLines) * box.configuration.lineHeight + PromptBox.inset * 2
    #expect(Double(box.panel.frame.height) == limit)
    #expect(box.textView.visibleRect.contains(box.caret.frame))

    // Scrolling back shows the start, and typing returns to the end.
    box.textView.scroll(.zero)
    #expect(box.textView.visibleRect.minY == 0)
    type("more", into: box)
    #expect(box.textView.visibleRect.contains(box.caret.frame))
}

@MainActor @Test func longTextStaysOnScreenNearTheTop() {
    _ = NSApplication.shared
    let box = PromptBox()
    box.place(textStart: NSPoint(x: 500, y: 880), within: area)
    type(String(repeating: "lots of words ", count: 200), into: box)
    #expect(area.contains(box.panel.frame))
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

@MainActor @Test func movingKeepsTheTextAndReadingPlace() {
    _ = NSApplication.shared
    let box = PromptBox()
    box.place(textStart: NSPoint(x: 500, y: 300), within: area)
    type(String(repeating: "lots of words ", count: 200), into: box)
    let before = box.panel.frame
    box.textView.scroll(.zero)

    box.move(textStart: NSPoint(x: 540, y: 330), within: area)
    #expect(box.panel.frame == before.offsetBy(dx: 40, dy: 30))
    #expect(box.textView.visibleRect.minY == 0)
}

@MainActor @Test func movingToTheTopShrinksButKeepsTheTypingCursorInView() {
    _ = NSApplication.shared
    let box = PromptBox()
    box.place(textStart: NSPoint(x: 500, y: 300), within: area)
    type(String(repeating: "lots of words ", count: 200), into: box)
    let height = box.panel.frame.height

    box.move(textStart: NSPoint(x: 500, y: 820), within: area)
    #expect(box.panel.frame.height < height)
    #expect(area.contains(box.panel.frame))
    #expect(box.textView.visibleRect.contains(box.caret.frame))
    box.move(textStart: NSPoint(x: 500, y: 300), within: area)
    #expect(box.panel.frame.height == height)
}
