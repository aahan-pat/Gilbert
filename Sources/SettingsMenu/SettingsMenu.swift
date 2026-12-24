import AppKit
import PromptBox
import SwiftUI

/// A settings menu that slides up in the bottom right corner of the screen.
@MainActor
public final class SettingsMenu: NSObject, NSWindowDelegate {
    public enum Ending {
        /// Closed with Escape, Return or the close button.
        case done
        /// The user started typing. The key they pressed belongs in the chat.
        case typed(NSEvent)
        /// The user went on to something else.
        case left
    }

    public let store: SettingsStore
    public var onClose: ((Ending) -> Void)?
    /// Whether the menu should stay open when it loses the keyboard, because it went to
    /// another part of Gilbert.
    public var shouldStayOpen: (() -> Bool)?

    public private(set) var isOpen = false
    public var isFocused: Bool { panel.isKeyWindow }
    /// Where the menu is on screen, once it has finished sliding in.
    public private(set) var frame = NSRect.zero

    let panel = SettingsPanel()
    private static let margin = 16.0

    public init(store: SettingsStore) {
        self.store = store
        super.init()
        panel.delegate = self
        panel.appearance = NSAppearance(named: .darkAqua)  // The menu is always dark.
        panel.contentView = NSHostingView(
            rootView: SettingsView(store: store) { [weak self] in self?.close(.done) })
        panel.onDone = { [weak self] in self?.close(.done) }
        panel.onType = { [weak self] in self?.close(.typed($0)) }
        panel.onRecordKey = { [weak self] in self?.record($0) ?? false }
    }

    /// Slides in and takes the keyboard.
    /// - Parameter area: The usable part of the screen to show it on.
    public func open(in area: NSRect) {
        frame = Self.frame(in: area)
        let wasOpen = isOpen
        isOpen = true
        if !wasOpen {
            let still = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
            panel.setFrame(still ? frame : frame.offsetBy(dx: 0, dy: -40), display: true)
            panel.alphaValue = 0
        }
        panel.makeKeyAndOrderFront(nil)
        // Otherwise the first text field takes the keyboard, and typing would go there.
        panel.makeFirstResponder(nil)
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.18
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().setFrame(frame, display: true)
            panel.animator().alphaValue = 1
        }
    }

    public func close(_ ending: Ending) {
        guard isOpen else { return }
        isOpen = false
        store.recording = nil
        store.shortcutProblem = nil
        panel.makeFirstResponder(nil)
        panel.orderOut(nil)
        onClose?(ending)
    }

    static func frame(in area: NSRect) -> NSRect {
        let size = SettingsView.size
        return NSRect(
            x: area.maxX - size.width - margin, y: area.minY + margin, width: size.width,
            height: size.height)
    }

    public func windowDidResignKey(_ notification: Notification) {
        // The next window only has the keyboard a moment later.
        DispatchQueue.main.async { [weak self] in
            guard let self, isOpen, !panel.isKeyWindow, shouldStayOpen?() != true else { return }
            close(.left)
        }
    }

    // MARK: - Recording a shortcut

    private func record(_ event: NSEvent) -> Bool {
        guard let action = store.recording, event.type == .keyDown else { return false }
        let shortcut = Shortcut(event)
        if shortcut == Shortcut("escape"), action != .close {
            store.shortcutProblem = nil
            store.recording = nil
            return true
        }
        guard let shortcut else {
            store.shortcutProblem = "Hold Control, Option or Command too"
            return true
        }
        store.shortcutProblem = action.problem(with: shortcut, in: store.settings)
        if store.shortcutProblem == nil {
            store.settings[keyPath: action.path] = shortcut.text
            store.recording = nil
        }
        return true
    }
}
