import AppKit

/// Gilbert's icon in the menu bar, and the menu it opens.
@MainActor
final class MenuBar {
    let textboxItem = MenuItem("Open Textbox")
    let catItem = MenuItem("Hide Cat")
    let settingsItem = MenuItem("Settings...")
    private let statusItem = NSStatusBar.system.statusItem(
        withLength: NSStatusItem.variableLength)

    init() {
        let menu = NSMenu()
        for item in [textboxItem, catItem, settingsItem] { menu.addItem(item) }
        menu.addItem(.separator())
        menu.addItem(
            NSMenuItem(
                title: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        statusItem.button?.image = NSImage(
            systemSymbolName: "cursorarrow.motionlines", accessibilityDescription: "Gilbert")
        statusItem.menu = menu
    }
}

/// A menu item that runs a closure.
final class MenuItem: NSMenuItem {
    var onChoose: (() -> Void)?

    init(_ title: String) {
        super.init(title: title, action: #selector(choose), keyEquivalent: "")
        target = self
    }

    @available(*, unavailable)
    required init(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    @objc func choose() { onChoose?() }
}
