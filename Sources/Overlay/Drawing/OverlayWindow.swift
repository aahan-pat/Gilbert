import AppKit

/// A transparent window that covers one screen and lets every click through.
final class OverlayWindow: NSWindow {
    let dotView: DotView

    init(screen: NSScreen) {
        dotView = DotView(frame: NSRect(origin: .zero, size: screen.frame.size))
        super.init(
            contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)

        isReleasedWhenClosed = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        ignoresMouseEvents = true
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        contentView = dotView
        setFrame(screen.frame, display: false)
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    /// Moves the dot to a point given in global screen coordinates.
    func moveDot(to point: SIMD2<Double>) {
        dotView.moveDot(to: CGPoint(x: point.x - frame.minX, y: point.y - frame.minY))
    }
}
