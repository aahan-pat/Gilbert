import AppKit
import Assistant
import CursorOverlay
import PromptBox
import SelectedText
import SettingsMenu

/// The Resources folder: images are in img, fonts are in font.
let resources = (Bundle.module.resourceURL ?? Bundle.module.bundleURL)
    .appending(path: "Resources")
/// Where Gilbert keeps its own files.
let support = URL.applicationSupportDirectory.appending(path: "Gilbert")

/// The menu bar app that connects the cat, the textbox, Claude and the settings.
@MainActor
final class DemoApp: NSObject, NSApplicationDelegate {
    private let overlay = CursorOverlay()
    private let promptBox: PromptBox
    private let assistant: ClaudeCode
    private let store: SettingsStore
    private let settingsMenu: SettingsMenu
    private var settings: Settings { store.settings }
    private var answering: Task<Void, Never>?
    /// As of the latest answer.
    private var usage = Usage()
    /// Whether /usage was typed, which shows more until the next question.
    private var showsUsageDetails = false
    /// Goes with the next question.
    private var highlight: Highlight?
    private var lookingForHighlight: Task<Void, Never>?
    /// Already part of this conversation, so it isn't sent again while still highlighted.
    private var sentHighlight: Highlight?
    /// Stopping, resetting and preparing happen in order, before the next question is sent.
    private var upkeep: Task<Void, Never>?
    private var quitSignals: [any DispatchSourceSignal] = []
    private var hotKeys: [KeySetting: HotKey] = [:]
    private var isRestoringKey = false
    private let image = NSImage(
        contentsOf: resources.appending(path: "img/\(ImageSettings.imageFile)"))
    private var statusItem: NSStatusItem?
    private let promptItem = NSMenuItem(
        title: "Open Textbox", action: #selector(togglePromptBox), keyEquivalent: "")
    private let toggleItem = NSMenuItem(
        title: "Hide Cat", action: #selector(toggleImage), keyEquivalent: "")

    override init() {
        let fonts = PromptBox.loadFonts(from: resources.appending(path: "font"))
        store = SettingsStore(
            defaults: .fromConfig, file: support.appending(path: "Settings.json"))
        store.fonts = fonts
        settingsMenu = SettingsMenu(store: store)
        promptBox = PromptBox(configuration: store.settings.promptBox)
        assistant = ClaudeCode(configuration: store.settings.claude)
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let menu = NSMenu()
        promptItem.target = self
        menu.addItem(promptItem)
        toggleItem.target = self
        menu.addItem(toggleItem)
        let settingsItem = NSMenuItem(
            title: "Settings...", action: #selector(openSettings), keyEquivalent: "")
        settingsItem.target = self
        menu.addItem(settingsItem)
        menu.addItem(.separator())
        menu.addItem(
            NSMenuItem(
                title: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.image = NSImage(
            systemSymbolName: "cursorarrow.motionlines", accessibilityDescription: "Cursor Overlay")
        item.menu = menu
        statusItem = item

        if image == nil { print("Can't use \(ImageSettings.imageFile), showing a dot.") }
        setUpPromptBox()
        setUpSettings()
        applyLook()
        overlay.start()
        registerKeys()
        setUpHighlights()
        quitCleanlyOnSignals()
        print("Cursor overlay is running. Press Control-C here to quit.")
    }

    /// Closes Claude Code and deletes the saved conversation before quitting.
    func applicationWillTerminate(_ notification: Notification) {
        let done = DispatchSemaphore(value: 0)
        Task.detached { [assistant] in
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

    private func setUpPromptBox() {
        promptBox.onSubmit = { [weak self] question in self?.ask(question) }
        promptBox.onShowUsage = { [weak self] in
            self?.showsUsageDetails.toggle()
            self?.showUsage()
        }
        promptBox.onStop = { [weak self] in self?.stopAnswering() }
        promptBox.onRemoveAttachment = { [weak self] in self?.highlight = nil }
        promptBox.onEnd = { [weak self] in
            guard let self else { return }
            sentHighlight = nil
            answering?.cancel()
            answering = nil
            showsUsageDetails = false
            afterUpkeep { [weak self] in
                await $0.reset()
                await self?.refreshUsage()
            }
            // After /new the textbox is still open, so get the next conversation ready.
            if promptBox.isVisible { afterUpkeep { await $0.prepare() } }
        }

        overlay.onMove = { [weak self] cursor in
            guard let self, promptBox.isVisible, promptBox.isFollowing else { return }
            promptBox.move(textStart: textStart(forCursor: cursor))
        }
        promptBox.onHide = { [weak self] in
            guard let self else { return }
            overlay.staysAwake = false
            showsUsageDetails = false
            if !settingsMenu.isFocused { settingsMenu.close(.left) }
        }
    }

    // MARK: - Settings

    private func setUpSettings() {
        promptBox.onOpenSettings = { [weak self] in self?.openSettings() }
        promptBox.onType = { [weak self] in self?.settingsMenu.close(.left) }
        settingsMenu.shouldStayOpen = { [weak self] in self?.promptBox.isFocused ?? false }
        settingsMenu.onClose = { [weak self] in self?.closedSettings($0) }
        store.onChange = { [weak self] old in
            guard let self else { return }
            applyLook()
            changeKeys(from: old)
        }
        // The keys in use have to be let go, or pressing one couldn't be recorded.
        store.onRecording = { [weak self] in
            guard let self else { return }
            if store.isRecording { releaseKeys() } else { registerKeys() }
        }
    }

    /// Shows the menu, with the textbox left in place to show changes as they're made.
    @objc private func openSettings() {
        let screen = NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) }
        guard let area = (screen ?? NSScreen.main)?.visibleFrame else { return }
        promptBox.isPinned = true
        promptBox.isFollowing = false
        settingsMenu.open(in: area)
        promptBox.moveAside(from: settingsMenu.frame)
    }

    private func closedSettings(_ ending: SettingsMenu.Ending) {
        promptBox.isPinned = false
        follow()
        let configuration = settings.claude
        afterUpkeep { await $0.configure(configuration) }
        if promptBox.isVisible { afterUpkeep { await $0.prepare() } }

        switch ending {
        case .done:
            if promptBox.isVisible { promptBox.focus() }
        case .typed(let key):
            if promptBox.isVisible { promptBox.focus() } else { togglePromptBox() }
            promptBox.type(key)
        case .left:
            if !promptBox.isFocused, !promptBox.hasConversation { promptBox.hide() }
        }
    }

    /// Updates the cat and the text to match the settings.
    private func applyLook() {
        overlay.configuration = settings.overlay(image: image)
        promptBox.configuration = settings.promptBox
        showUsage()
        toggleItem.title = settings.showsImage ? "Hide Cat" : "Show Cat"
        if settingsMenu.isOpen { promptBox.moveAside(from: settingsMenu.frame) }
    }

    // MARK: - Keys that work in every app

    private typealias KeySetting = WritableKeyPath<Settings, String>

    private func registerKeys() {
        register(\.shortcut, for: promptItem, "open the textbox") { [weak self] in
            self?.togglePromptBox()
        }
        register(\.catKey, for: toggleItem, "show or hide the cat") { [weak self] in
            self?.toggleImage()
        }
    }

    private func register(
        _ setting: KeySetting, for item: NSMenuItem, _ purpose: String,
        action: @escaping () -> Void
    ) {
        guard hotKeys[setting] == nil else { return }
        guard let shortcut = Shortcut(settings[keyPath: setting]) else {
            return print("\"\(settings[keyPath: setting])\" isn't a key Gilbert can use.")
        }
        item.keyEquivalent = shortcut.menuKey
        item.keyEquivalentModifierMask = shortcut.modifiers
        hotKeys[setting] = HotKey(shortcut, action: action)
        if hotKeys[setting] == nil {
            print("Can't use \(shortcut.name). Another app or copy of Gilbert may be using it.")
        } else {
            print("Press \(shortcut.name) to \(purpose).")
        }
    }

    private func releaseKeys() {
        hotKeys.values.forEach { $0.unregister() }
        hotKeys = [:]
    }

    /// Starts using changed keys. Goes back to the old one if another app has the new one.
    private func changeKeys(from old: Settings) {
        let changed = [\.shortcut, \.catKey].filter { (setting: KeySetting) in
            settings[keyPath: setting] != old[keyPath: setting]
        }
        guard !changed.isEmpty, !isRestoringKey else { return }
        releaseKeys()
        registerKeys()
        for setting in changed where hotKeys[setting] == nil {
            let text = settings[keyPath: setting]
            isRestoringKey = true
            store.settings[keyPath: setting] = old[keyPath: setting]
            isRestoringKey = false
            store.shortcutProblem = "\(Shortcut(text)?.name ?? text) is already used"
        }
        registerKeys()
    }

    // MARK: - Asking

    private func setUpHighlights() {
        guard settings.usesHighlightedText, !SelectionReader.isAllowed else { return }
        SelectionReader.askForPermission()
        print(
            "To use highlighted text, add \(SelectionReader.permissionHolder) to",
            "System Settings > Privacy & Security > \(SelectionReader.settingsPage),",
            "then restart Gilbert.")
    }

    /// Notes what's highlighted, to go with the next question. Call this before the
    /// textbox takes the keyboard.
    private func pickUpHighlight() {
        lookingForHighlight?.cancel()
        guard settings.usesHighlightedText, !promptBox.isAnswering else { return }
        let app = NSWorkspace.shared.frontmostApplication
        let name = app?.localizedName ?? "this app"
        promptBox.notice = nil
        var found: String?
        switch SelectionReader.read() {
        case .text(let text):
            found = text
        case .nothing:
            print("No highlighted text found in \(name).")
        case .notReady:
            if let app { keepLookingForHighlight(in: app.processIdentifier, name: name) }
        case .notAllowed:
            promptBox.notice =
                "Can't see highlighted text in \(name). Allow it for "
                + "\(SelectionReader.permissionHolder) in \(SelectionReader.settingsPage)."
        }
        if !attach(found), !promptBox.hasConversation { highlight = nil }
        promptBox.attachment = highlight?.summary
    }

    /// Returns false if there's nothing new to attach.
    private func attach(_ text: String?) -> Bool {
        guard let text, let found = Highlight(text, limit: settings.highlightLimit),
            found != sentHighlight
        else { return false }
        highlight = found
        promptBox.attachment = found.summary
        return true
    }

    /// Chrome and similar apps need a moment the first time. The textbox is open meanwhile.
    private func keepLookingForHighlight(in process: pid_t, name: String) {
        lookingForHighlight = Task { [weak self] in
            for _ in 0..<20 {
                try? await Task.sleep(for: .milliseconds(100))
                guard !Task.isCancelled else { return }
                if case .text(let text) = SelectionReader.read(from: process) {
                    _ = self?.attach(text)
                    return
                }
            }
            print("No highlighted text found in \(name).")
        }
    }

    private func ask(_ question: String) {
        lookingForHighlight?.cancel()
        let message = highlight?.message(with: question) ?? question
        sentHighlight = highlight ?? sentHighlight
        highlight = nil
        showsUsageDetails = false
        showUsage()
        answering = Task { [assistant, promptBox, upkeep] in
            await upkeep?.value
            guard !Task.isCancelled else { return }
            do {
                for try await piece in await assistant.ask(message) {
                    guard !Task.isCancelled else { return }
                    promptBox.appendAnswer(piece)
                }
                await refreshUsage()
                guard !Task.isCancelled else { return }
                promptBox.finishAnswer()
            } catch {
                await refreshUsage()
                guard !Task.isCancelled else { return }
                sentHighlight = nil  // It may not have arrived, so allow it again.
                print("Claude isn't working: \(error.localizedDescription)")
                promptBox.finishAnswer(note: settings.errorMessage)
            }
        }
    }

    private func stopAnswering() {
        answering?.cancel()
        answering = nil
        afterUpkeep { [weak self] in
            await $0.stop()
            await self?.refreshUsage()
        }
    }

    private func refreshUsage() async {
        usage = await assistant.usage
        showUsage()
    }

    private func showUsage() {
        if showsUsageDetails {
            promptBox.usage = .init(usage.details(), tone: .normal)
        } else if settings.showsUsage, let summary = usage.summary() {
            promptBox.usage = .init(summary, tone: usage.isNearLimit() ? .warning : .faded)
        } else {
            promptBox.usage = nil
        }
    }

    private func afterUpkeep(_ work: @escaping @Sendable (ClaudeCode) async -> Void) {
        upkeep = Task { [assistant, upkeep] in
            await upkeep?.value
            await work(assistant)
        }
    }

    @objc private func togglePromptBox() {
        if promptBox.isVisible {
            // Clicking another app leaves a conversation open, so come back to it first.
            if promptBox.isFocused { return promptBox.hide() }
            pickUpHighlight()
            promptBox.focus()
        } else {
            pickUpHighlight()
            showUsage()  // A limit may have started over since it was last open.
            promptBox.show(
                textStart: textStart(forCursor: overlay.trailingPoint),
                following: settings.followsCursor)
            follow()
            afterUpkeep { await $0.prepare() }
        }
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

    @objc private func toggleImage() {
        store.settings.showsImage.toggle()
    }
}

let app = NSApplication.shared
let demo = DemoApp()
app.delegate = demo
app.setActivationPolicy(.accessory)  // No Dock icon.
app.run()
