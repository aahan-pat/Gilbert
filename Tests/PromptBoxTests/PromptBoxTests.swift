import AppKit
import Carbon.HIToolbox
import Testing

@testable import PromptBox

private let area = NSRect(x: 0, y: 0, width: 1500, height: 900)

@MainActor private func type(_ text: String, into box: PromptBox) {
    box.textView.insertText(text, replacementRange: NSRange(location: NSNotFound, length: 0))
}

@MainActor @Test func staysOnScreenInCorners() {
    _ = NSApplication.shared
    let box = PromptBox()
    for start in [NSPoint(x: -20, y: -20), NSPoint(x: 1490, y: 0), NSPoint(x: 1490, y: 890)] {
        let origin = box.origin(textStart: start, within: area)
        let firstLine = NSRect(origin: origin, size: NSSize(width: box.width, height: 34))
        #expect(area.contains(firstLine))
    }
}

/// The fonts that ship with the app.
private let fontFolder = URL(filePath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    .appending(path: "Sources/CursorOverlayDemo/Resources/font")

@MainActor @Test func loadsTheIncludedFonts() {
    let names = ["DotGothic16-Regular", "Tiny5-Regular", "m5x7"]
    #expect(PromptBox.loadFonts(from: fontFolder) == names)
    for name in names {
        var configuration = PromptBox.Configuration()
        configuration.fontName = name
        #expect(TextStyle(configuration).font.fontName == name)
    }
}

@Test func understandsWrittenShortcuts() throws {
    let tab = try #require(Shortcut("option+tab"))
    #expect(tab.name == "Option + Tab" && tab.menuKey == "\t")
    #expect(tab.keyCode == UInt32(kVK_Tab) && tab.carbonModifiers == UInt32(optionKey))
    #expect(Shortcut(" Alt + TAB ") == tab)

    let letter = try #require(Shortcut("cmd+shift+ctrl+g"))
    #expect(letter.name == "Control + Shift + Command + G")
    #expect(letter.carbonModifiers == UInt32(controlKey | shiftKey | cmdKey))
}

@Test(arguments: ["", "a", "space", "delete", ",", "shift+g", "option+", "option+!", "option+gg", "hyper+g", "+g"])
func rejectsUnusableShortcuts(text: String) {
    #expect(Shortcut(text) == nil)
}

@MainActor @Test func keysOnTheirOwnOnlyWorkInTheTextbox() throws {
    for text in ["return", "escape", "tab", "shift+return"] {
        let shortcut = try #require(Shortcut(text))
        #expect(!shortcut.worksEverywhere && HotKey(shortcut) {} == nil)
    }
    #expect(Shortcut("cmd+shift+z")?.isForEditing == true)
    #expect(Shortcut("command+n")?.isForEditing == false)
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

/// Sends the event macOS would send, using an obscure shortcut to avoid clashes.
@MainActor @Test func hotKeyRunsItsActionUntilUnregistered() throws {
    _ = NSApplication.shared
    var presses = 0
    let hotKey = try #require(
        HotKey(
            keyCode: UInt32(kVK_F19), modifiers: UInt32(controlKey | optionKey | shiftKey | cmdKey)
        ) { presses += 1 })

    func press() {
        var event: EventRef?
        CreateEvent(
            nil, OSType(kEventClassKeyboard), UInt32(kEventHotKeyPressed), 0, 0, &event)
        var id = EventHotKeyID(signature: HotKey.signature, id: hotKey.id)
        SetEventParameter(
            event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
            MemoryLayout<EventHotKeyID>.size, &id)
        SendEventToEventTarget(event, GetEventDispatcherTarget())
        ReleaseEvent(event)
    }
    press()
    #expect(presses == 1)
    hotKey.unregister()
    press()
    #expect(presses == 1)
}
