import AppKit

/// Looks at the pixels of an image.
enum Artwork {
    /// The bounds of an image with no see-through margin.
    static let full = CGRect(x: 0, y: 0, width: 1, height: 1)

    /// The original pixels, if the image is a bitmap such as a PNG.
    static func bitmap(of image: NSImage) -> NSBitmapImageRep? {
        image.representations.lazy.compactMap { $0 as? NSBitmapImageRep }.first
    }

    /// The drawn area once the image is centered in a square, as fractions of that
    /// square with the origin at the bottom left. Nil if nothing is visible.
    static func bounds(of image: NSImage) -> CGRect? {
        guard
            let picture = bitmap(of: image)?.cgImage
                ?? image.cgImage(forProposedRect: nil, context: nil, hints: nil)
        else { return nil }

        // Large images are shrunk first; this only needs to be roughly right for them.
        let longest = Double(max(picture.width, picture.height))
        let shrink = min(1, 256 / longest)
        let width = max(1, Int(Double(picture.width) * shrink))
        let height = max(1, Int(Double(picture.height) * shrink))
        var alpha = [UInt8](repeating: 0, count: width * height)
        let drawn = alpha.withUnsafeMutableBytes { buffer in
            guard
                let context = CGContext(
                    data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
                    bytesPerRow: width, space: CGColorSpaceCreateDeviceGray(),
                    bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue)
            else { return false }
            context.draw(picture, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return nil }

        let visible = alpha.indices.filter { alpha[$0] > 25 }
        guard let top = visible.first.map({ $0 / width }),
            let bottom = visible.last.map({ $0 / width }),
            let left = visible.lazy.map({ $0 % width }).min(),
            let right = visible.lazy.map({ $0 % width }).max()
        else { return nil }

        let side = Double(max(width, height))
        let marginX = (side - Double(width)) / 2
        let marginY = (side - Double(height)) / 2
        return CGRect(
            x: (marginX + Double(left)) / side,
            y: (marginY + Double(height - 1 - bottom)) / side,
            width: Double(right - left + 1) / side,
            height: Double(bottom - top + 1) / side)
    }
}
