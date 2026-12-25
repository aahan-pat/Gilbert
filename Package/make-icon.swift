// Draws the app icon: the cat, enlarged with crisp pixels, on a pink rounded square.
// Usage: swift make-icon.swift <cat.png> <output.iconset>
import AppKit

let arguments = CommandLine.arguments
guard arguments.count == 3,
    let source = NSImage(contentsOfFile: arguments[1])?.representations.first
        as? NSBitmapImageRep,
    let cat = source.cgImage
else { fatalError("Usage: make-icon.swift <cat.png> <output.iconset>") }
let folder = URL(filePath: arguments[2])
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let side = points * scale
        let context = CGContext(
            data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        // Apple's icon shape leaves about a tenth of the width empty on each side.
        let box = CGRect(x: 0, y: 0, width: side, height: side)
            .insetBy(dx: Double(side) * 0.098, dy: Double(side) * 0.098)
        context.setFillColor(CGColor(srgbRed: 1, green: 0.71, blue: 0.75, alpha: 1))
        context.addPath(
            CGPath(
                roundedRect: box, cornerWidth: box.width * 0.225, cornerHeight: box.width * 0.225,
                transform: nil))
        context.fillPath()

        // Whole screen pixels for each of the cat's, except in icons too small for that.
        let wanted = box.width * 0.92 / Double(cat.width)
        let each = wanted >= 1 ? wanted.rounded(.down) : wanted
        context.interpolationQuality = wanted >= 1 ? .none : .high
        let size = CGSize(width: Double(cat.width) * each, height: Double(cat.height) * each)
        context.draw(
            cat,
            in: CGRect(
                x: ((Double(side) - size.width) / 2).rounded(),
                y: ((Double(side) - size.height) / 2).rounded(),
                width: size.width, height: size.height))

        let name = "icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png"
        let image = NSBitmapImageRep(cgImage: context.makeImage()!)
        try image.representation(using: .png, properties: [:])!
            .write(to: folder.appending(path: name))
    }
}
