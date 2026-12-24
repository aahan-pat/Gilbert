import AppKit
import Testing

@testable import SettingsMenu

private let area = NSRect(x: 0, y: 0, width: 1500, height: 900)

@MainActor private func makeMenu() -> SettingsMenu {
    _ = NSApplication.shared
    let file = URL.temporaryDirectory.appending(path: "Gilbert \(UUID()).json")
    return SettingsMenu(store: SettingsStore(defaults: Settings(), file: file))
}

@MainActor private func press(
    _ characters: String, code: UInt16 = 0, _ modifiers: NSEvent.ModifierFlags = [],
    in menu: SettingsMenu
) {
    let event = NSEvent.keyEvent(
        with: .keyDown, location: .zero, modifierFlags: modifiers, timestamp: 0,
        windowNumber: menu.panel.windowNumber, context: nil, characters: characters,
        charactersIgnoringModifiers: characters, isARepeat: false, keyCode: code)!
    menu.panel.sendEvent(event)
}

@MainActor @Test func opensInTheBottomRightCorner() {
    let frame = SettingsMenu.frame(in: area)
    #expect(frame.maxX == 1484 && frame.minY == 16)
}

@MainActor @Test func typingClosesTheMenuAndPassesTheKeyOn() {
    let menu = makeMenu()
    var typed = ""
    var ended = 0
    menu.onClose = {
        ended += 1
        if case .typed(let event) = $0 { typed += event.characters ?? "" }
    }
    menu.open(in: area)
    #expect(menu.isOpen && !menu.panel.isEditing)
    press("\u{F700}", code: 126, in: menu)  // Up arrow.
    press("a", .command, in: menu)
    #expect(menu.isOpen)
    press("h", code: 4, in: menu)
    #expect(!menu.isOpen && typed == "h" && ended == 1)

    menu.open(in: area)
    press("\u{1B}", code: 53, in: menu)
    #expect(!menu.isOpen && typed == "h" && ended == 2)
}

@MainActor @Test func typingInAFieldOfTheMenuKeepsItOpen() {
    let menu = makeMenu()
    menu.open(in: area)
    defer { menu.close(.done) }
    let field = NSTextView(frame: NSRect(x: 0, y: 0, width: 100, height: 20))
    menu.panel.contentView?.addSubview(field)
    menu.panel.makeFirstResponder(field)
    press("h", code: 4, in: menu)
    #expect(menu.isOpen && field.string == "h")
    press("\u{1B}", code: 53, in: menu)  // Leaves the field first.
    #expect(menu.isOpen && !menu.panel.isEditing)
}

@MainActor @Test func recordsKeys() {
    let menu = makeMenu()
    let store = menu.store
    menu.open(in: area)
    defer { menu.close(.done) }

    store.recording = .open
    press("g", code: 5, in: menu)
    #expect(store.isRecording && store.shortcutProblem != nil)
    press("\r", code: 36, in: menu)  // Return alone would stop working in other apps.
    #expect(store.isRecording && store.shortcutProblem != nil)
    press("g", code: 5, [.control, .option], in: menu)
    #expect(!store.isRecording && store.shortcutProblem == nil && menu.isOpen)
    #expect(store.settings.shortcut == "control+option+g")

    store.recording = .cat
    press("\u{1B}", code: 53, .shift, in: menu)
    #expect(store.isRecording && store.shortcutProblem != nil)
    press("g", code: 5, [.control, .option], in: menu)
    #expect(store.shortcutProblem == "Already used for: Open or hide Gilbert")
    press("c", code: 8, .option, in: menu)
    #expect(!store.isRecording && store.settings.catKey == "option+c")

    store.recording = .send
    press("c", code: 8, .command, in: menu)  // Copy.
    #expect(store.isRecording && store.shortcutProblem?.contains("editing") == true)
    press("n", code: 45, .command, in: menu)
    #expect(store.shortcutProblem == "Already used for: New conversation")
    press("\r", code: 36, .command, in: menu)
    #expect(!store.isRecording && store.settings.sendKey == "command+return")
}

@MainActor @Test func escapeCancelsRecordingUnlessItCanBeTheKey() {
    let menu = makeMenu()
    menu.open(in: area)
    defer { menu.close(.done) }
    menu.store.settings.closeKey = "command+w"
    menu.store.recording = .send
    press("\u{1B}", code: 53, in: menu)
    #expect(!menu.store.isRecording && menu.isOpen && menu.store.settings.sendKey == "return")
    menu.store.recording = .close
    press("\u{1B}", code: 53, in: menu)
    #expect(!menu.store.isRecording && menu.isOpen && menu.store.settings.closeKey == "escape")
}
