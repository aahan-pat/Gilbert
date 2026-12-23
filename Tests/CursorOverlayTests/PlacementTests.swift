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
