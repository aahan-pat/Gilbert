import AppKit
import CursorOverlay

/// Change this to resize the image: 2 is double, 0.5 is half.
let imageScale = 1.0

/// True keeps pixel art crisp. Use false for photos and smooth artwork.
let isPixelArt = true

/// A tiny menu bar app for trying the overlay on its own.
@MainActor
final class DemoApp: NSObject, NSApplicationDelegate {
    private let overlay = CursorOverlay()
    private var statusItem: NSStatusItem?
    private let toggleItem = NSMenuItem(
        title: "Hide Overlay", action: #selector(toggleOverlay), keyEquivalent: "")

    func applicationDidFinishLaunching(_ notification: Notification) {
        let menu = NSMenu()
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

        loadImage()
        overlay.start()
        print("Cursor overlay is running. Press Control-C here to quit.")
    }

    /// Uses Resources/cursor.png if it exists, otherwise keeps the plain dot.
    private func loadImage() {
        let url = Bundle.module.url(
            forResource: "cursor", withExtension: "png", subdirectory: "Resources")
        guard let url, let image = NSImage(contentsOf: url) else {
            print("No usable image at Sources/CursorOverlayDemo/Resources/cursor.png, showing a dot.")
            return
        }
        overlay.configuration.image = image
        overlay.configuration.size = 48
        overlay.configuration.scale = imageScale
        overlay.configuration.isPixelArt = isPixelArt
        print("Using your image: cursor.png")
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
