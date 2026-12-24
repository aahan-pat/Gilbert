import AppKit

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

    var color: NSColor { configuration.textColor }
    var accent: NSColor { configuration.accentColor }

    /// For sent questions and hints.
    var dimmed: NSColor { color.withAlphaComponent(configuration.dimmedOpacity) }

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

    /// The glow is dark behind bright text and the other way around, so text stays readable
    /// over any window.
    var attributes: [NSAttributedString.Key: Any] {
        let glow = NSShadow()
        glow.shadowBlurRadius = 3
        glow.shadowOffset = .zero
        glow.shadowColor = NSColor(white: color.isBright ? 0.1 : 1, alpha: configuration.glowStrength)
        return [
            .font: font, .foregroundColor: color, .paragraphStyle: paragraph,
            .shadow: glow,
        ]
    }
}
