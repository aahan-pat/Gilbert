import AppKit
import QuartzCore

/// Shows an image or dot that follows the cursor, above other apps and on every screen.
///
/// Call `start()` to show it and `stop()` to remove it.
@MainActor
public final class CursorOverlay: NSObject {
    public struct Configuration {
        /// Image to show. When nil, a plain dot is drawn instead.
        public var image: NSImage? {
            didSet { artwork = image.flatMap(Artwork.bounds(of:)) ?? Artwork.full }
        }
        /// The part of the square that is drawn on, as fractions of its size.
        private var artwork = Artwork.full
        /// Hides the image or dot, while still reporting where it would be.
        public var isHidden = false
        /// Keeps hard pixel edges instead of smoothing the image when it is resized.
        public var isPixelArt = false
        /// Longest side of the image, or diameter of the dot, in points.
        public var size: Double = 24
        /// Makes the image or dot bigger or smaller: 2 is double, 0.5 is half.
        public var scale: Double = 1
        /// Gap between the cursor's tip and the overlay's top-left corner, in points.
        /// Positive width moves it right; positive height moves it down.
        public var offset = CGSize(width: 14, height: 14)
        /// Color of the dot. Ignored when there is an image.
        public var color: NSColor = .systemPurple.withAlphaComponent(0.6)
        /// How hard the dot is pulled toward the cursor. Higher is faster.
        public var stiffness: Double = 200
        /// How quickly the wobble dies out. Lower is bouncier.
        public var damping: Double = 20

        public init() {}

        /// The size actually drawn on screen.
        ///
        /// Pixel art is rounded to the nearest size where every image pixel covers the
        /// same number of Retina screen pixels (half a point each), so none look uneven.
        var scaledSize: Double {
            let wanted = max(0, size * scale)
            guard isPixelArt, let pixels = bitmap.map({ max($0.pixelsWide, $0.pixelsHigh) }),
                pixels > 0
            else { return wanted }
            let screenPixelsEach = max(1, (wanted * 2 / Double(pixels)).rounded())
            return Double(pixels) * screenPixelsEach / 2
        }

        /// The image's original pixels, if it is a bitmap such as a PNG.
        var bitmap: NSBitmapImageRep? {
            image?.representations.lazy.compactMap { $0 as? NSBitmapImageRep }.first
        }

        /// Where the visible part of the image rests for a given cursor position, in
        /// screen coordinates. Leaves out any see-through margin around the drawing.
        public func visibleFrame(forCursor cursor: CGPoint) -> CGRect {
            let center = restingPoint(forCursor: SIMD2(cursor.x, cursor.y))
            let side = scaledSize
            return CGRect(
                x: center.x - side / 2 + artwork.minX * side,
                y: center.y - side / 2 + artwork.minY * side,
                width: artwork.width * side, height: artwork.height * side)
        }

        /// Where the overlay's center should rest for a given cursor position.
        /// Screen coordinates start at the bottom left, so moving down subtracts.
        func restingPoint(forCursor cursor: SIMD2<Double>) -> SIMD2<Double> {
            SIMD2(
                cursor.x + offset.width + scaledSize / 2,
                cursor.y - offset.height - scaledSize / 2)
        }
    }

    public var configuration: Configuration {
        didSet {
            applyStyle()
            resume()
        }
    }

    public private(set) var isRunning = false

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
    private var eventMonitors: [Any] = []
    private var spring = Spring(position: .zero)
    private var lastFrameTime: CFTimeInterval?

    public init(configuration: Configuration = Configuration()) {
        self.configuration = configuration
        super.init()
    }

    public func start() {
        guard !isRunning else { return }
        isRunning = true
        spring.snap(to: targetPosition)
        buildWindows()

        // The frame loop pauses when the dot is at rest; mouse movement wakes it.
        // The global monitor sees events sent to other apps, the local one our own.
        let events: NSEvent.EventTypeMask = [
            .mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged,
        ]
        let global = NSEvent.addGlobalMonitorForEvents(matching: events) { [weak self] _ in
            self?.resume()
        }
        let local = NSEvent.addLocalMonitorForEvents(matching: events) { [weak self] event in
            self?.resume()
            return event
        }
        eventMonitors = [global, local].compactMap { $0 }

        NotificationCenter.default.addObserver(
            self, selector: #selector(screensChanged),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
    }

    /// Removes the overlay and stops all background work.
    public func stop() {
        guard isRunning else { return }
        isRunning = false
        NotificationCenter.default.removeObserver(self)
        eventMonitors.forEach(NSEvent.removeMonitor)
        eventMonitors = []
        removeWindows()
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
