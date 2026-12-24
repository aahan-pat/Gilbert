import AppKit

/// The conversation so far: questions, answers and short notes.
@MainActor
final class Transcript {
    let view: PixelTextView
    /// The latest answer exactly as it arrived, for copying.
    private(set) var latestAnswer = ""
    private let style: TextStyle
    private var dark = true

    init(style: TextStyle, wrapWidth: Double, inset: Double) {
        self.style = style
        view = PixelTextView(wrapWidth: wrapWidth, inset: inset, editable: false)
    }

    var isEmpty: Bool { view.string.isEmpty }

    func clear() {
        view.show(NSAttributedString())
        latestAnswer = ""
    }

    func use(dark: Bool) { self.dark = dark }

    /// A line about something that was sent along with the question after it.
    func addAttachment(_ text: String) {
        startLine()
        add(
            style.configuration.attachmentMarker + "\t" + style.drawable(text),
            color: style.dimmed(dark: dark), marked: true)
    }

    func addQuestion(_ text: String) {
        latestAnswer = ""
        startLine()
        // A line separator keeps pasted lines in one paragraph, so they stay aligned.
        let lines = text.replacingOccurrences(of: "\n", with: "\u{2028}")
        add(
            style.configuration.questionMarker + "\t" + lines, color: style.dimmed(dark: dark),
            marked: true)
    }

    /// Adds the next piece of the answer. The first piece gets the marker.
    func addAnswer(_ piece: String) {
        let isFirst = latestAnswer.isEmpty
        // Leading blank lines would leave the marker on a line of its own.
        let piece = isFirst ? String(piece.drop(while: \.isWhitespace)) : piece
        guard !piece.isEmpty else { return }
        if isFirst {
            startLine()
            add(
                style.configuration.answerMarker + "\t", color: style.accent(dark: dark),
                marked: true)
        }
        // Only the first paragraph has a marker; the rest are indented to match it.
        var marked = !latestAnswer.contains("\n")
        latestAnswer += piece
        let color = style.color(dark: dark)
        for (index, line) in style.drawable(piece).components(separatedBy: "\n").enumerated() {
            if index > 0 {
                add("\n", color: color, marked: marked)
                marked = false
            }
            add(line, color: color, marked: marked)
        }
    }

    /// A short remark from Gilbert itself, such as "Stopped".
    func addNote(_ text: String) {
        startLine()
        add(text, color: style.accent(dark: dark), marked: false)
    }

    private func startLine() {
        if !isEmpty, !view.string.hasSuffix("\n") {
            add("\n", color: .clear, marked: false)
        }
    }

    private func add(_ text: String, color: NSColor, marked: Bool) {
        var attributes = style.attributes(dark: dark)
        attributes[.foregroundColor] = color
        attributes[.paragraphStyle] = marked ? style.markedParagraph : style.indentedParagraph
        view.append(NSAttributedString(string: text, attributes: attributes))
    }
}
