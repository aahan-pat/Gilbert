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
        /// Used for the answer marker, the waiting animation and notes.
        public var darkModeAccentColor = NSColor.systemPink
        public var lightModeAccentColor = NSColor.systemPink
        /// How visible sent questions and hints are, from 0 (hidden) to 1 (like answers).
        public var dimmedOpacity = 0.55
        /// Shown in front of questions and the line being typed.
        public var questionMarker = ">"
        /// Shown in front of answers.
        public var answerMarker = "*"
        /// Shown in front of a line about something sent along with the question.
        public var attachmentMarker = "+"
        /// The waiting animation, one step after another.
        public var waitingMarkers = ["·", "+", "*", "+"]
        /// One of these is shown while waiting for an answer.
        public var waitingWords = ["Thinking"]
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
    /// A line that starts with a marker, a tab, then text. Wrapped lines align with the text.
    let markedParagraph: NSParagraphStyle
    /// A line without a marker, aligned with the text of marked lines.
    let indentedParagraph: NSParagraphStyle
    /// Room for the widest marker and the space after it.
    let indent: Double
    let configuration: PromptBox.Configuration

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

        let attributes: [NSAttributedString.Key: Any] = [.font: font]
        let markers =
            [
                configuration.questionMarker, configuration.answerMarker,
                configuration.attachmentMarker,
            ]
            + configuration.waitingMarkers
        let widths = markers.map {
            ($0 as NSString).size(withAttributes: attributes).width
        }
        let space = (" " as NSString).size(withAttributes: attributes).width
        indent = ((widths.max() ?? 0) + space).rounded(.up)
        let marked = style.mutableCopy() as! NSMutableParagraphStyle
        marked.headIndent = indent
        marked.tabStops = [NSTextTab(textAlignment: .left, location: indent)]
        markedParagraph = marked
        let indented = style.mutableCopy() as! NSMutableParagraphStyle
        indented.headIndent = indent
        indented.firstLineHeadIndent = indent
        indentedParagraph = indented
    }

    /// From the top of a line down to where the letters sit.
    var baseline: Double { configuration.lineHeight + font.descender.rounded() }

    /// The typing cursor is slightly taller than a capital letter.
    var caretHeight: Double { font.capHeight.rounded() + 4 }
    var caretTop: Double { baseline - font.capHeight.rounded() - 2 }

    func accent(dark: Bool) -> NSColor {
        dark ? configuration.darkModeAccentColor : configuration.lightModeAccentColor
    }

    /// For sent questions and hints.
    func dimmed(dark: Bool) -> NSColor {
        color(dark: dark).withAlphaComponent(configuration.dimmedOpacity)
    }

    /// Swaps typographic characters the font lacks for plain ones, so they don't appear
    /// in a mismatched font.
    func drawable(_ text: String) -> String {
        let plain: [Character: String] = [
            "\u{2018}": "'", "\u{2019}": "'", "\u{201C}": "\"", "\u{201D}": "\"",
            "\u{2013}": "-", "\u{2014}": "-", "\u{2026}": "...", "\u{2022}": "-",
            "\u{00A0}": " ",
        ]
        let covered = font.coveredCharacterSet
        return text.reduce(into: "") { result, character in
            if let swap = plain[character], let scalar = character.unicodeScalars.first,
                !covered.contains(scalar)
            {
                result += swap
            } else {
                result.append(character)
            }
        }
    }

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
