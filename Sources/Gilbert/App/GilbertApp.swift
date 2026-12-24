import AppKit
import CursorOverlay
import PromptBox
import SettingsMenu

/// Connects the cat, the textbox, Claude and the settings. Start reading here.
@MainActor
final class GilbertApp: NSObject, NSApplicationDelegate {
    /// The Resources folder: images are in img, fonts are in font.
    private static let resources = (Bundle.module.resourceURL ?? Bundle.module.bundleURL)
        .appending(path: "Resources")

    private let overlay = CursorOverlay()
    private let promptBox: PromptBox
    private let chat: Chat
    private let store: SettingsStore
    private let problems = Problems()
    private let settingsMenu: SettingsMenu
    private lazy var menuBar = MenuBar()
    private let globalKeys: GlobalKeys
    private let image = NSImage(
        contentsOf: resources.appending(path: "img/\(ImageSettings.imageFile)"))
    private var quitSignals: [any DispatchSourceSignal] = []
    private var settings: Settings { store.settings }

    override init() {
        // Before anything that uses them.
        let fonts = PromptBox.loadFonts(from: Self.resources.appending(path: "font"))
        store = SettingsStore(
            defaults: .fromConfig,
            file: .applicationSupportDirectory.appending(path: "Gilbert/Settings.json"))
        store.fonts = fonts
        settingsMenu = SettingsMenu(store: store)
        promptBox = PromptBox(configuration: store.settings.promptBox)
        chat = Chat(promptBox: promptBox, store: store, problems: problems)
        globalKeys = GlobalKeys(store: store, problems: problems)
        super.init()
    }

    // MARK: - Starting and quitting

    func applicationDidFinishLaunching(_ notification: Notification) {
        connectMenuBarAndKeys()
        if image == nil {
            problems.report("Can't use \(ImageSettings.imageFile), showing a dot.", from: .image)
        }
        connectTextbox()
        connectSettings()
        applyLook()
        overlay.start()
        globalKeys.register()
        chat.highlights.checkPermission()
        quitCleanlyOnSignals()
        print("Gilbert is running. Press Control-C here to quit.")
    }

    /// Opening the app again while it's running shows the textbox.
    func applicationShouldHandleReopen(
        _ sender: NSApplication, hasVisibleWindows: Bool
    ) -> Bool {
        if !promptBox.isFocused { toggleTextbox() }
        return false
    }

    /// Closes Claude Code and deletes the saved conversation before quitting.
    func applicationWillTerminate(_ notification: Notification) {
        let done = DispatchSemaphore(value: 0)
        Task.detached { [assistant = chat.assistant] in
            await assistant.reset()
            done.signal()
        }
        _ = done.wait(timeout: .now() + 3)
    }

    /// Makes Control-C in Terminal quit the same way as the menu does.
    private func quitCleanlyOnSignals() {
        for name in [SIGINT, SIGTERM, SIGHUP] {
            signal(name, SIG_IGN)
            let source = DispatchSource.makeSignalSource(signal: name, queue: .main)
            source.setEventHandler { MainActor.assumeIsolated { NSApp.terminate(nil) } }
            source.resume()
            quitSignals.append(source)
        }
    }

    // MARK: - Connecting the parts

    private func connectMenuBarAndKeys() {
        menuBar.textboxItem.onChoose = { [weak self] in self?.toggleTextbox() }
        menuBar.catItem.onChoose = { [weak self] in self?.toggleCat() }
        menuBar.settingsItem.onChoose = { [weak self] in self?.openSettings() }
        globalKeys.add(
            \.shortcut, source: .textboxKey, item: menuBar.textboxItem,
            purpose: "open the textbox")
        globalKeys.add(
            \.catKey, source: .catKey, item: menuBar.catItem, purpose: "show or hide the cat")
        globalKeys.onFix = { [weak self] in self?.openSettings(showingKeys: true) }
        problems.onChange = { [weak self] in
            guard let self else { return }
            menuBar.show(problems.all)
        }
    }

    private func connectTextbox() {
        overlay.onMove = { [weak self] cursor in
            guard let self, promptBox.isVisible, promptBox.isFollowing else { return }
            promptBox.move(textStart: textStart(forCursor: cursor))
        }
        promptBox.onHide = { [weak self] in
            guard let self else { return }
            overlay.staysAwake = false
            chat.showsUsageDetails = false
            if !settingsMenu.isFocused { settingsMenu.close(.left) }
        }
        promptBox.onExit = { NSApp.terminate(nil) }
        promptBox.onOpenSettings = { [weak self] in self?.openSettings() }
        promptBox.onType = { [weak self] in self?.settingsMenu.close(.left) }
    }

    private func connectSettings() {
        settingsMenu.shouldStayOpen = { [weak self] in self?.promptBox.isFocused ?? false }
        settingsMenu.onClose = { [weak self] in self?.closedSettings($0) }
        store.onChange = { [weak self] old in
            guard let self else { return }
            applyLook()
            globalKeys.change(from: old)
        }
        store.onSave = { [weak self] error in
            guard let error else { self?.problems.clear(.settings); return }
            self?.problems.report("Couldn't save the settings: \(error)", from: .settings)
        }
        store.onOpensAtLogin = { [weak self] in self?.openAtLogin($0) }
        // The keys in use have to be let go, or pressing one couldn't be recorded.
        store.onRecording = { [weak self] in
            guard let self else { return }
            if store.isRecording { globalKeys.release() } else { globalKeys.register() }
        }
    }

    // MARK: - The cat and the textbox

    /// Updates the cat and the text to match the settings.
    private func applyLook() {
        overlay.configuration = settings.overlay(image: image)
        promptBox.configuration = settings.promptBox
        chat.showUsage()
        menuBar.catItem.title = settings.showsImage ? "Hide Cat" : "Show Cat"
        if settingsMenu.isOpen { promptBox.moveAside(from: settingsMenu.frame) }
    }

    private func toggleCat() {
        store.settings.showsImage.toggle()
    }

    private func toggleTextbox() {
        // Clicking another app leaves a conversation open, so come back to it first.
        if promptBox.isFocused { return promptBox.hide() }
        chat.highlights.pickUp()
        if promptBox.isVisible { return promptBox.focus() }
        chat.showUsage()  // A limit may have started over since it was last open.
        promptBox.show(
            textStart: textStart(forCursor: overlay.trailingPoint),
            following: settings.followsCursor)
        follow()
        chat.prepare()
    }

    /// Mirrors the image: same left edge, and as far above the cursor's tip as the image
    /// is below it.
    private func textStart(forCursor cursor: CGPoint) -> CGPoint {
        let image = overlay.configuration.visibleFrame(forCursor: cursor)
        return CGPoint(x: image.minX, y: cursor.y + (cursor.y - image.maxY))
    }

    /// Keeps the text beside the cursor, if that's turned on and there is any.
    private func follow() {
        promptBox.isFollowing = settings.followsCursor && !settingsMenu.isOpen
        overlay.staysAwake = promptBox.isFollowing && promptBox.isVisible
    }

    // MARK: - The settings menu

    /// Shows the menu, with the textbox left in place to show changes as they're made.
    private func openSettings(showingKeys: Bool = false) {
        let screen = NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) }
        guard let area = (screen ?? NSScreen.main)?.visibleFrame else { return }
        promptBox.isPinned = true
        promptBox.isFollowing = false
        store.opensAtLogin = LoginItem.isAvailable ? LoginItem.isOn : nil
        if showingKeys { store.showKeys() }
        settingsMenu.open(in: area)
        promptBox.moveAside(from: settingsMenu.frame)
    }

    private func openAtLogin(_ isOn: Bool) {
        problems.clear(.login)
        do {
            try LoginItem.turn(on: isOn)
        } catch where !LoginItem.needsApproval {
            problems.report(
                "Couldn't change opening at login: \(error.localizedDescription)", from: .login)
        } catch {}
        if isOn, LoginItem.needsApproval {
            problems.report(
                "Allow Gilbert in System Settings > General > Login Items", from: .login,
                fix: LoginItem.openSystemSettings)
            LoginItem.openSystemSettings()
        }
        store.opensAtLogin = LoginItem.isOn
    }

    private func closedSettings(_ ending: SettingsMenu.Ending) {
        promptBox.isPinned = false
        follow()
        chat.configure(settings.claude)

        switch ending {
        case .done:
            if promptBox.isVisible { promptBox.focus() }
        case .typed(let key):
            if promptBox.isVisible { promptBox.focus() } else { toggleTextbox() }
            promptBox.type(key)
        case .left:
            if !promptBox.isFocused, !promptBox.hasConversation { promptBox.hide() }
        }
    }
}
