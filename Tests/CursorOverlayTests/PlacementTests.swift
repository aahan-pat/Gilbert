import AppKit
import Testing

@testable import CursorOverlay

@Test func restsBelowAndRightOfCursor() {
    var configuration = CursorOverlay.Configuration()
    configuration.size = 40
    configuration.offset = CGSize(width: 10, height: 5)
    let point = configuration.restingPoint(forCursor: SIMD2(100, 100))
    #expect(point == SIMD2(130, 75))
}

@Test func scalingKeepsTheGapFromTheCursor() {
    var configuration = CursorOverlay.Configuration()
    configuration.size = 40
    configuration.scale = 2
    configuration.offset = CGSize(width: 10, height: 5)
    let point = configuration.restingPoint(forCursor: SIMD2(100, 100))
    #expect(configuration.scaledSize == 80)
    #expect(point == SIMD2(150, 55))
}

@Test func pixelArtSnapsToWholePixels() throws {
    let bitmap = try #require(
        NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: 23, pixelsHigh: 23, bitsPerSample: 8,
            samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
    let image = NSImage(size: NSSize(width: 23, height: 23))
    image.addRepresentation(bitmap)

    var configuration = CursorOverlay.Configuration()
    configuration.image = image
    configuration.size = 48
    #expect(configuration.scaledSize == 48)
    configuration.isPixelArt = true
    #expect(configuration.scaledSize == 46)  // 4 Retina pixels per image pixel.
    configuration.scale = 0.01
    #expect(configuration.scaledSize == 11.5)  // Never below 1 each.
}

@Test func visibleFrameLeavesOutTheTransparentMargin() throws {
    // A 10 x 10 image with only a 4 x 2 block drawn, 3 from the left and 1 from the top.
    let bitmap = try #require(
        NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: 10, pixelsHigh: 10, bitsPerSample: 8,
            samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
    for y in 0..<10 {
        for x in 0..<10 {
            let drawn = (3..<7).contains(x) && (1..<3).contains(y)
            bitmap.setColor(
                NSColor(deviceRed: 0, green: 0, blue: 0, alpha: drawn ? 1 : 0), atX: x, y: y)
        }
    }
    let image = NSImage(size: NSSize(width: 10, height: 10))
    image.addRepresentation(bitmap)

    var configuration = CursorOverlay.Configuration()
    configuration.image = image
    configuration.size = 100
    configuration.offset = .zero
    // The square spans x 0...100 and y -100...0 when the cursor is at zero.
    let frame = configuration.visibleFrame(forCursor: .zero)
    #expect(abs(frame.minX - 30) < 0.001 && abs(frame.maxX - 70) < 0.001)
    #expect(abs(frame.maxY + 10) < 0.001 && abs(frame.minY + 30) < 0.001)
}
