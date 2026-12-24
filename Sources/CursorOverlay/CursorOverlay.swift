import AppKit
import QuartzCore

/// Shows an image or dot that follows the cursor, above other apps and on every screen.
///
/// Call `start()` once to show it. To hide it for a while, use `configuration.isHidden`.
@MainActor
public final class CursorOverlay: NSObject {
    public var configuration: Configuration {
        didSet {
            applyStyle()
            resume()
        }
    }

    /// Called on every frame with the point the image is following from. It trails the
    /// real cursor by the same amount as the image, so anything placed relative to it
    /// moves together with the image.
    public var onMove: ((CGPoint) -> Void)?

    /// Keeps frames coming while the image is at rest. Turn this on only while
    /// something else depends on `onMove`.
    public var staysAwake = false {
        didSet { if staysAwake { resume() } }
    }

    /// The point `onMove` reports, available at any time while running.
    public var trailingPoint: CGPoint {
        let rest = configuration.restingPoint(forCursor: .zero)
        return CGPoint(x: spring.position.x - rest.x, y: spring.position.y - rest.y)
    }

    private var windows: [OverlayWindow] = []
    private var displayLink: CADisplayLink?
    private var spring = Spring(position: .zero)
    private var lastFrameTime: CFTimeInterval?

    public init(configuration: Configuration = Configuration()) {
        self.configuration = configuration
        super.init()
    }

    public func start() {
        guard windows.isEmpty else { return }
        spring.snap(to: targetPosition)
        buildWindows()

        // The frame loop pauses when the dot is at rest; mouse movement wakes it.
        // The global monitor sees events sent to other apps, the local one our own.
        let events: NSEvent.EventTypeMask = [
            .mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged,
        ]
        NSEvent.addGlobalMonitorForEvents(matching: events) { [weak self] _ in
            self?.resume()
        }
        NSEvent.addLocalMonitorForEvents(matching: events) { [weak self] event in
            self?.resume()
            return event
        }

        NotificationCenter.default.addObserver(
            self, selector: #selector(screensChanged),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
    }

    // MARK: - Windows

    private func buildWindows() {
        removeWindows()
        windows = NSScreen.screens.map(OverlayWindow.init(screen:))
        applyStyle()
        for window in windows {
            window.moveDot(to: spring.position)
            window.orderFrontRegardless()
        }
        displayLink = windows.first?.dotView.displayLink(
            target: self, selector: #selector(frame(_:)))
        displayLink?.add(to: .main, forMode: .common)
    }

    private func removeWindows() {
        displayLink?.invalidate()
        displayLink = nil
        lastFrameTime = nil
        windows.forEach { $0.close() }
        windows = []
    }

    private func applyStyle() {
        for window in windows {
            window.dotView.style(configuration)
        }
    }

    @objc private func screensChanged() {
        buildWindows()
    }

    // MARK: - Frame loop

    private var targetPosition: SIMD2<Double> {
        let location = NSEvent.mouseLocation
        return configuration.restingPoint(forCursor: SIMD2(location.x, location.y))
    }

    private func resume() {
        guard let displayLink, displayLink.isPaused else { return }
        lastFrameTime = nil
        displayLink.isPaused = false
    }

    @objc private func frame(_ link: CADisplayLink) {
        let target = targetPosition
        // Cap the time step so a stall doesn't fling the dot across the screen.
        let elapsed = lastFrameTime.map { link.timestamp - $0 } ?? link.duration
        let dt = min(elapsed, 1.0 / 30.0)
        lastFrameTime = link.timestamp

        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            spring.snap(to: target)
        } else {
            spring.advance(
                toward: target, stiffness: configuration.stiffness,
                damping: configuration.damping, dt: dt)
        }

        if spring.isSettled(at: target) {
            spring.snap(to: target)
            link.isPaused = !staysAwake
        }
        windows.forEach { $0.moveDot(to: spring.position) }
        onMove?(trailingPoint)
    }
}
