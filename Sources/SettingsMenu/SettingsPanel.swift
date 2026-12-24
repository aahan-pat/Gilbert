import AppKit
import Carbon.HIToolbox
import PromptBox

/// The menu's window. Decides which keys belong to the menu and which mean the user has
/// gone back to typing.
final class SettingsPanel: NSPanel {
    /// Escape or Return was pressed.
    var onDone: (() -> Void)?
    /// A letter was typed that isn't meant for the menu.
    var onType: ((NSEvent) -> Void)?
    /// Takes every key while a new shortcut is being recorded. Returns false otherwise.
    var onRecordKey: ((NSEvent) -> Bool)?

    init() {
        super.init(
            contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered,
            defer: false)
        isReleasedWhenClosed = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        level = NSWindow.Level(NSWindow.Level.floating.rawValue + 1)  // Above the textbox.
        hidesOnDeactivate = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
    }

    override var canBecomeKey: Bool { true }

    /// Whether one of the menu's own text fields is being typed in.
    var isEditing: Bool { firstResponder is NSTextView }

    override func sendEvent(_ event: NSEvent) {
        switch event.type {
        case .keyDown where handle(event): return
        case .leftMouseDown where isEditing && !isTextField(at: event.locationInWindow):
            makeFirstResponder(nil)
        default: break
        }
        super.sendEvent(event)
    }

    private func handle(_ event: NSEvent) -> Bool {
        if onRecordKey?(event) == true { return true }
        let key = Int(event.keyCode)
        let isEscape = key == kVK_Escape
        if isEditing {
            if isEscape { makeFirstResponder(nil) }
            return isEscape
        }
        if isEscape || key == kVK_Return || key == kVK_ANSI_KeypadEnter {
            onDone?()
            return true
        }
        guard event.modifierFlags.isDisjoint(with: [.command, .control]),
            let character = event.characters?.unicodeScalars.first,
            !CharacterSet.controlCharacters.contains(character),
            !(0xF700...0xF8FF).contains(character.value)  // Arrows and function keys.
        else { return false }
        onType?(event)
        return true
    }

    private func isTextField(at point: NSPoint) -> Bool {
        guard let content = contentView else { return false }
        let point = content.superview?.convert(point, from: nil) ?? point
        var view = content.hitTest(point)
        while let current = view {
            if current is NSTextView || current is NSTextField { return true }
            view = current.superview
        }
        return false
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if onRecordKey?(event) == true { return true }
        guard isEditing, let action = EditingShortcut.action(for: event) else {
            return super.performKeyEquivalent(with: event)
        }
        return firstResponder?.tryToPerform(action, with: nil) ?? false
    }
}
