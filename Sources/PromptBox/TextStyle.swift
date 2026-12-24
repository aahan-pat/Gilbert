import AppKit

extension PromptBox {
    /// How the typed text looks and how much room it gets.
    public struct Configuration {
        /// The font's PostScript name. It must be installed on this Mac or loaded with
        /// `PromptBox.loadFonts(from:)`. Nil uses a standard monospaced font.
        public var fontName: String?
        public var fontSize = 16.0
        /// Distance from one line to the next, in points.
        public var lineHeight = 20.0
        /// How wide a line can get before it wraps, in points.
        public var textWidth = 300.0
        /// How many lines are shown before the text starts to scroll.
        public var maxLines = 8
        public var darkModeColor = NSColor.white
        public var lightModeColor = NSColor(white: 0.1, alpha: 1)
        /// Strength of the soft glow around the text, from 0 to 1.
        public var glowStrength = 0.6

        public init() {}
    }

    /// Makes every .ttf and .otf file in a folder available to this app by name.
    public static func loadFonts(from folder: URL) {
        let files = try? FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: nil)
        for file in files ?? [] where ["ttf", "otf"].contains(file.pathExtension.lowercased()) {
            CTFontManagerRegisterFontsForURL(file as CFURL, .process, nil)
        }
    }
}

/// The font and measurements worked out from a configuration.
@MainActor
struct TextStyle {
    let font: NSFont
    let paragraph: NSParagraphStyle
    private let configuration: PromptBox.Configuration

    init(_ configuration: PromptBox.Configuration) {
        self.configuration = configuration
        let size = configuration.fontSize
        let named = configuration.fontName.flatMap { NSFont(name: $0, size: size) }
        if let name = configuration.fontName, named == nil {
            print("No font named \(name), using a standard one.")
        }
        font = named ?? .monospacedSystemFont(ofSize: size, weight: .regular)
        let style = NSMutableParagraphStyle()
        style.minimumLineHeight = configuration.lineHeight
        style.maximumLineHeight = configuration.lineHeight
        paragraph = style
    }

    /// From the top of a line down to where the letters sit.
    var baseline: Double { configuration.lineHeight + font.descender.rounded() }

    /// The typing cursor is slightly taller than a capital letter.
    var caretHeight: Double { font.capHeight.rounded() + 4 }
    var caretTop: Double { baseline - font.capHeight.rounded() - 2 }

    func color(dark: Bool) -> NSColor {
        dark ? configuration.darkModeColor : configuration.lightModeColor
    }

    /// The glow is the opposite shade, so text stays readable over a mismatched window.
    func attributes(dark: Bool) -> [NSAttributedString.Key: Any] {
        let glow = NSShadow()
        glow.shadowBlurRadius = 3
        glow.shadowOffset = .zero
        glow.shadowColor = color(dark: !dark).withAlphaComponent(configuration.glowStrength)
        return [
            .font: font, .foregroundColor: color(dark: dark), .paragraphStyle: paragraph,
            .shadow: glow,
        ]
    }
}
