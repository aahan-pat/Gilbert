import AppKit
import Carbon.HIToolbox
import Testing

@testable import PromptBox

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
