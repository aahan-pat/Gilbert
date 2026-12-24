import AppKit

/// A small invisible window that sits under the cursor and passes scrolling on.
/// Any click closes the textbox, just as clicking elsewhere does.
final class ScrollCatcher: NSPanel {
    var onScroll: ((NSEvent) -> Void)?
    var onClick: (() -> Void)?

    private static let side = 80.0

    init() {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: Self.side, height: Self.side),
            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isReleasedWhenClosed = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        level = .floating
        hidesOnDeactivate = false
        ignoresMouseEvents = false  // Receive the mouse even though nothing is drawn.
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
    }

    override var canBecomeKey: Bool { false }

    func follow(_ cursor: NSPoint) {
        let origin = NSPoint(x: cursor.x - Self.side / 2, y: cursor.y - Self.side / 2)
        if frame.origin != origin { setFrameOrigin(origin) }
        if !isVisible { orderFrontRegardless() }
    }

    override func sendEvent(_ event: NSEvent) {
        switch event.type {
        case .scrollWheel: onScroll?(event)
        case .leftMouseDown, .rightMouseDown, .otherMouseDown: onClick?()
        default: super.sendEvent(event)
        }
    }
}
