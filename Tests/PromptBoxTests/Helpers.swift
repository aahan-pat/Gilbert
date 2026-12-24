import AppKit

@testable import PromptBox

/// Stands in for the screen, so tests don't depend on the real one.
let area = NSRect(x: 0, y: 0, width: 1500, height: 900)

/// The fonts that ship with the app.
let fontFolder = URL(filePath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    .appending(path: "Sources/Gilbert/Resources/font")

@MainActor func makeBox(textStart: NSPoint = NSPoint(x: 500, y: 300)) -> PromptBox {
    _ = NSApplication.shared
    let box = PromptBox()
    box.place(textStart: textStart, within: area)
    return box
}

@MainActor func type(_ text: String, into box: PromptBox) {
    box.textView.insertText(text, replacementRange: NSRange(location: NSNotFound, length: 0))
}

@MainActor func submit(_ text: String, to box: PromptBox) {
    type(text, into: box)
    box.textView.doCommand(by: #selector(NSResponder.insertNewline(_:)))
}

@MainActor func pressEscape(in box: PromptBox) {
    box.textView.doCommand(by: #selector(NSResponder.cancelOperation(_:)))
}
