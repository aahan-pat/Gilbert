import AppKit

extension NSColor {
    /// Reads a color written like "#FFB5BF". Returns nil for anything else.
    public convenience init?(hex: String) {
        let digits = hex.hasPrefix("#") ? hex.dropFirst() : Substring(hex)
        guard digits.count == 6, digits.allSatisfy(\.isHexDigit), let value = Int(digits, radix: 16)
        else { return nil }
        self.init(
            srgbRed: Double(value >> 16) / 255, green: Double(value >> 8 & 0xFF) / 255,
            blue: Double(value & 0xFF) / 255, alpha: 1)
    }

    /// The color written like "#FFB5BF".
    public var hex: String {
        guard let color = usingColorSpace(.sRGB) else { return "#000000" }
        let parts = [color.redComponent, color.greenComponent, color.blueComponent]
        return "#" + parts.map { String(format: "%02X", Int(($0 * 255).rounded())) }.joined()
    }

    /// Whether dark text is easier to read on this color than light text.
    public var isBright: Bool {
        guard let color = usingColorSpace(.sRGB) else { return true }
        return color.redComponent * 0.3 + color.greenComponent * 0.59
            + color.blueComponent * 0.11 > 0.6
    }
}
