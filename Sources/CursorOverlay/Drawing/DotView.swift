import AppKit

/// Draws the image, or a plain dot when there is none. To change how the overlay looks, change this file.
final class DotView: NSView {
    private let dot = CALayer()
    private var isPixelArt = false

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.addSublayer(dot)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func style(_ configuration: CursorOverlay.Configuration) {
        let size = configuration.scaledSize
        let scale = window?.backingScaleFactor ?? 2
        isPixelArt = configuration.isPixelArt
        withoutAnimation {
            dot.bounds = CGRect(x: 0, y: 0, width: size, height: size)
            dot.contentsScale = scale
            dot.isHidden = configuration.isHidden
            if let image = configuration.image {
                if isPixelArt, let pixels = configuration.bitmap?.cgImage {
                    dot.contents = pixels
                    dot.magnificationFilter = .nearest
                } else {
                    dot.contents = image.layerContents(forContentsScale: scale)
                    dot.magnificationFilter = .linear
                }
                dot.contentsGravity = .resizeAspect  // Never stretch the image.
                dot.minificationFilter = .trilinear  // Keep large images smooth when shrunk.
                dot.backgroundColor = nil
                dot.cornerRadius = 0
            } else {
                dot.contents = nil
                dot.backgroundColor = configuration.color.cgColor
                dot.cornerRadius = size / 2
            }
        }
    }

    func moveDot(to point: CGPoint) {
        var point = point
        if isPixelArt {
            // Line up with the screen's pixels so the art doesn't shimmer as it moves.
            let scale = dot.contentsScale
            let half = dot.bounds.width / 2
            point.x = ((point.x - half) * scale).rounded() / scale + half
            point.y = ((point.y - half) * scale).rounded() / scale + half
        }
        withoutAnimation { dot.position = point }
    }

    /// Core Animation animates changes by default, which would fight the spring.
    private func withoutAnimation(_ changes: () -> Void) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        changes()
        CATransaction.commit()
    }
}
