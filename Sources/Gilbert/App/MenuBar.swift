import AppKit

/// Gilbert's icon in the menu bar, and the menu it opens.
@MainActor
final class MenuBar {
    let textboxItem = MenuItem("Open Textbox")
    let catItem = MenuItem("Hide Cat")
    let settingsItem = MenuItem("Settings...")
    private var problemItems: [NSMenuItem] = []
    private let menu = NSMenu()
    private let statusItem = NSStatusBar.system.statusItem(
        withLength: NSStatusItem.variableLength)

    init() {
        for item in [textboxItem, catItem, settingsItem] { menu.addItem(item) }
        menu.addItem(.separator())
        menu.addItem(
            NSMenuItem(
                title: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        statusItem.menu = menu
        show([])
    }

    /// Lists problems at the top of the menu, and changes the icon while there are any.
    func show(_ problems: [Problems.Problem]) {
        statusItem.button?.image = NSImage(
            systemSymbolName: problems.isEmpty
                ? "cursorarrow.motionlines" : "exclamationmark.triangle",
            accessibilityDescription: problems.isEmpty ? "Gilbert" : "Gilbert has a problem")
        problemItems.forEach(menu.removeItem)
        problemItems = problems.map { problem in
            let item = MenuItem(problem.text)
            item.onChoose = problem.fix
            return item
        }
        if !problems.isEmpty { problemItems.append(.separator()) }
        for (index, item) in problemItems.enumerated() { menu.insertItem(item, at: index) }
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

    /// Grays out items that do nothing.
    override var isEnabled: Bool {
        get { onChoose != nil }
        set {}
    }
}
