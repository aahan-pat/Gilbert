import AppKit
import Testing

@testable import PromptBox

@MainActor @Test func loadsTheIncludedFonts() {
    let names = ["DotGothic16-Regular", "Tiny5-Regular", "m5x7"]
    #expect(PromptBox.loadFonts(from: fontFolder) == names)
    for name in names {
        var configuration = PromptBox.Configuration()
        configuration.fontName = name
        #expect(TextStyle(configuration).font.fontName == name)
    }
}

@MainActor @Test func lineHeightIsExactForEveryFont() {
    _ = NSApplication.shared
    PromptBox.loadFonts(from: fontFolder)
    for name in ["m5x7", "Tiny5-Regular", "DotGothic16-Regular"] {
        var configuration = PromptBox.Configuration()
        configuration.fontName = name
        configuration.lineHeight = 26
        let box = PromptBox(configuration: configuration)
        box.place(textStart: NSPoint(x: 500, y: 500), within: area)
        type("hello", into: box)
        #expect(Double(box.panel.frame.height) == 26 + PromptBox.inset * 2, "\(name)")
    }
}

@MainActor @Test func typingCursorSitsRightAfterTheText() {
    _ = NSApplication.shared
    var configuration = PromptBox.Configuration()
    PromptBox.loadFonts(from: fontFolder)
    configuration.fontName = "DotGothic16-Regular"
    let box = PromptBox(configuration: configuration)
    box.place(textStart: NSPoint(x: 500, y: 500), within: area)
    #expect(Double(box.caret.frame.minX) == PromptBox.inset)
    type("hello", into: box)  // Five letters, 8 points each.
    #expect(Double(box.caret.frame.minX) == PromptBox.inset + 40)
    type(" ", into: box)
    #expect(Double(box.caret.frame.minX) == PromptBox.inset + 48)
}

@MainActor @Test func swapsOnlyCharactersTheFontLacks() {
    PromptBox.loadFonts(from: fontFolder)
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

@MainActor @Test func glowContrastsWithTheText() {
    func glow(_ color: NSColor) -> NSColor? {
        var configuration = PromptBox.Configuration()
        configuration.textColor = color
        return (TextStyle(configuration).attributes[.shadow] as? NSShadow)?.shadowColor
    }
    #expect(glow(.white)?.isBright == false)
    #expect(glow(.black)?.isBright == true)
}

@MainActor @Test func changingTheLookKeepsTheConversation() throws {
    let box = makeBox()
    box.attachment = "text"
    submit("hello", to: box)
    for piece in ["\nHi ", "there.\n\n", "Bye."] { box.appendAnswer(piece) }
    box.finishAnswer(note: "Stopped")
    type("typing", into: box)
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
