import AppKit
import Assistant
import CursorOverlay
import PromptBox
import SelectedText

/// The Resources folder: images are in img, fonts are in font.
let resources = (Bundle.module.resourceURL ?? Bundle.module.bundleURL)
    .appending(path: "Resources")

/// A tiny menu bar app for trying the overlay on its own.
@MainActor
final class DemoApp: NSObject, NSApplicationDelegate {
    private let overlay = CursorOverlay()
    private let promptBox = DemoApp.makePromptBox()
    private let assistant: any Assistant = DemoApp.makeAssistant()
    private var answering: Task<Void, Never>?
    /// Goes with the next question.
    private var highlight: Highlight?
    /// Already part of this conversation, so it isn't sent again while still highlighted.
    private var sentHighlight: Highlight?
    /// Stopping, resetting and preparing happen in order, before the next question is sent.
    private var upkeep: Task<Void, Never>?
    private var quitSignals: [any DispatchSourceSignal] = []
    private var hotKey: HotKey?
    private var statusItem: NSStatusItem?
    private let toggleItem = NSMenuItem(
        title: "Hide Overlay", action: #selector(toggleOverlay), keyEquivalent: "")

    func applicationDidFinishLaunching(_ notification: Notification) {
        let menu = NSMenu()
        let promptItem = NSMenuItem(
            title: "Open Textbox", action: #selector(togglePromptBox),
            keyEquivalent: TextSettings.shortcutKey.lowercased())
        promptItem.keyEquivalentModifierMask = TextSettings.shortcutModifiers
        promptItem.target = self
        menu.addItem(promptItem)
        toggleItem.target = self
        menu.addItem(toggleItem)
        menu.addItem(.separator())
        menu.addItem(
            NSMenuItem(
                title: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.image = NSImage(
            systemSymbolName: "cursorarrow.motionlines", accessibilityDescription: "Cursor Overlay")
        item.menu = menu
        statusItem = item

        setUpOverlay()
        setUpPromptBox()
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

    private static func makeAssistant() -> any Assistant {
        var configuration = ClaudeCode.Configuration()
        configuration.locations = AssistantSettings.claudeLocations
        configuration.model = AssistantSettings.model
        configuration.effort = AssistantSettings.effort
        configuration.instructions = AssistantSettings.instructions
        configuration.idleTime = .seconds(AssistantSettings.quietMinutes * 60)
        return ClaudeCode(configuration: configuration)
    }

    private func setUpOverlay() {
        var configuration = CursorOverlay.Configuration()
        configuration.offset = CGSize(
            width: ImageSettings.distanceRight, height: ImageSettings.distanceBelow)
        configuration.stiffness = ImageSettings.chaseSpeed
        configuration.damping = ImageSettings.wobbleControl

        let url = resources.appending(path: "img/\(ImageSettings.imageFile)")
        if let image = NSImage(contentsOf: url) {
            configuration.image = image
            configuration.size = ImageSettings.imageSize
            configuration.scale = ImageSettings.imageScale
            configuration.isPixelArt = ImageSettings.isPixelArt
            print("Using your image: \(ImageSettings.imageFile)")
        } else {
            print(
                "No usable image at Sources/CursorOverlayDemo/Resources/img/\(ImageSettings.imageFile),",
                "showing a dot.")
        }
        overlay.configuration = configuration
        overlay.start()
    }

    private static func makePromptBox() -> PromptBox {
        PromptBox.loadFonts(from: resources.appending(path: "font"))
        var configuration = PromptBox.Configuration()
        configuration.fontName = TextSettings.fontName
        configuration.fontSize = TextSettings.fontSize
        configuration.lineHeight = TextSettings.lineHeight
        configuration.textWidth = TextSettings.textWidth
        configuration.maxLines = TextSettings.maxLines
        configuration.darkModeColor = TextSettings.textColorInDarkMode
        configuration.lightModeColor = TextSettings.textColorInLightMode
        configuration.darkModeAccentColor = TextSettings.accentColorInDarkMode
        configuration.lightModeAccentColor = TextSettings.accentColorInLightMode
        configuration.dimmedOpacity = TextSettings.dimmedOpacity
        configuration.questionMarker = TextSettings.questionMarker
        configuration.answerMarker = TextSettings.answerMarker
        configuration.attachmentMarker = TextSettings.highlightMarker
        configuration.waitingMarkers = TextSettings.waitingMarkers
        configuration.glowStrength = TextSettings.glowStrength
        configuration.waitingWords = TextSettings.waitingWords
        return PromptBox(configuration: configuration)
    }

    private func setUpPromptBox() {
        promptBox.onSubmit = { [weak self] question in self?.ask(question) }
        promptBox.onStop = { [weak self] in self?.stopAnswering() }
        promptBox.onRemoveAttachment = { [weak self] in self?.highlight = nil }
        promptBox.onEnd = { [weak self] in
            guard let self else { return }
            sentHighlight = nil
            answering?.cancel()
            answering = nil
            afterUpkeep { await $0.reset() }
            // After /new the textbox is still open, so get the next conversation ready.
            if promptBox.isVisible { afterUpkeep { await $0.prepare() } }
        }

        if TextSettings.followsCursor {
            overlay.onMove = { [weak self] cursor in
                guard let self, promptBox.isVisible else { return }
                promptBox.move(textStart: textStart(forCursor: cursor))
            }
        }
        promptBox.onHide = { [weak self] in self?.overlay.staysAwake = false }

        hotKey = HotKey(key: TextSettings.shortcutKey, modifiers: TextSettings.shortcutModifiers) {
            [weak self] in self?.togglePromptBox()
        }
        if hotKey == nil {
            print(
                "Can't use \(shortcutName). Another app or copy of Gilbert may be using it,",
                "or it isn't a letter or number with Control, Option or Command.")
        } else {
            print("Press \(shortcutName) to open the textbox.")
        }
    }

    private func setUpHighlights() {
        guard AssistantSettings.usesHighlightedText, !SelectionReader.isAllowed else { return }
        SelectionReader.askForPermission()
        print(
            "To use highlighted text, add \(SelectionReader.permissionHolder) to",
            "System Settings > Privacy & Security > \(SelectionReader.settingsPage),",
            "then restart Gilbert.")
    }

    /// Notes what's highlighted, to go with the next question. Call this before the
    /// textbox takes the keyboard.
    private func pickUpHighlight() {
        guard AssistantSettings.usesHighlightedText, !promptBox.isAnswering else { return }
        let app = NSWorkspace.shared.frontmostApplication?.localizedName ?? "this app"
        promptBox.notice = nil
        var found: Highlight?
        switch SelectionReader.read() {
        case .text(let text):
            found = Highlight(text, limit: AssistantSettings.highlightLimit)
        case .nothing:
            print("No highlighted text found in \(app).")
        case .notAllowed:
            promptBox.notice =
                "Can't see highlighted text in \(app). Allow it for "
                + "\(SelectionReader.permissionHolder) in \(SelectionReader.settingsPage)."
        }
        if let found, found != sentHighlight {
            highlight = found
        } else if !promptBox.hasConversation {
            highlight = nil
        }
        promptBox.attachment = highlight?.summary
    }

    private func ask(_ question: String) {
        let message = highlight?.message(with: question) ?? question
        sentHighlight = highlight ?? sentHighlight
        highlight = nil
        answering = Task { [assistant, promptBox, upkeep] in
            await upkeep?.value
            guard !Task.isCancelled else { return }
            do {
                for try await piece in await assistant.ask(message) {
                    guard !Task.isCancelled else { return }
                    promptBox.appendAnswer(piece)
                }
                guard !Task.isCancelled else { return }
                promptBox.finishAnswer()
            } catch {
                guard !Task.isCancelled else { return }
                sentHighlight = nil  // It may not have arrived, so allow it again.
                print("Claude isn't working: \(error.localizedDescription)")
                promptBox.finishAnswer(note: AssistantSettings.errorMessage)
            }
        }
    }

    private func stopAnswering() {
        answering?.cancel()
        answering = nil
        afterUpkeep { await $0.stop() }
    }

    private func afterUpkeep(_ work: @escaping @Sendable (any Assistant) async -> Void) {
        upkeep = Task { [assistant, upkeep] in
            await upkeep?.value
            await work(assistant)
        }
    }

    /// The shortcut in words, such as "Control-Option-G".
    private var shortcutName: String {
        let names: [(NSEvent.ModifierFlags, String)] = [
            (.control, "Control"), (.option, "Option"), (.shift, "Shift"), (.command, "Command"),
        ]
        let held = names.filter { TextSettings.shortcutModifiers.contains($0.0) }.map(\.1)
        return (held + [TextSettings.shortcutKey.uppercased()]).joined(separator: "-")
    }

    @objc private func togglePromptBox() {
        if promptBox.isVisible {
            // Clicking another app leaves a conversation open, so come back to it first.
            if promptBox.isFocused { return promptBox.hide() }
            pickUpHighlight()
            promptBox.focus()
        } else {
            pickUpHighlight()
            let follow = TextSettings.followsCursor && overlay.isRunning
            promptBox.show(
                textStart: textStart(
                    forCursor: follow ? overlay.trailingPoint : NSEvent.mouseLocation),
                following: follow)
            overlay.staysAwake = follow
            afterUpkeep { await $0.prepare() }
        }
    }

    /// Mirrors the image: same left edge, and as far above the cursor's tip as the image
    /// is below it.
    private func textStart(forCursor cursor: CGPoint) -> CGPoint {
        let image = overlay.configuration.visibleFrame(forCursor: cursor)
        return CGPoint(x: image.minX, y: cursor.y + (cursor.y - image.maxY))
    }

    @objc private func toggleOverlay() {
        if overlay.isRunning { overlay.stop() } else { overlay.start() }
        toggleItem.title = overlay.isRunning ? "Hide Overlay" : "Show Overlay"
    }
}

let app = NSApplication.shared
let demo = DemoApp()
app.delegate = demo
app.setActivationPolicy(.accessory)  // No Dock icon.
app.run()
