import AppKit

extension CursorOverlay {
    /// What the overlay looks like and how it moves.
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
        var bitmap: NSBitmapImageRep? { image.flatMap(Artwork.bitmap(of:)) }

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
}
