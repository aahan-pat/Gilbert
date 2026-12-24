import AppKit

/// The conversation so far: questions, answers and short notes.
@MainActor
final class Transcript {
    let view: PixelTextView
    /// The latest answer exactly as it arrived, for copying.
    private(set) var latestAnswer = ""
    private var style: TextStyle
    /// What was added, in order, so it can be drawn again in another style.
    private var entries: [Entry] = []

    private enum Entry {
        case question(String), answer(String), note(String), attachment(String)
    }

    init(style: TextStyle, wrapWidth: Double, inset: Double) {
        self.style = style
        view = PixelTextView(wrapWidth: wrapWidth, inset: inset, editable: false)
    }

    var isEmpty: Bool { view.string.isEmpty }

    func clear() {
        view.show(NSAttributedString())
        latestAnswer = ""
        entries = []
    }

    /// Draws everything again in another style.
    func use(style: TextStyle) {
        self.style = style
        let old = entries
        clear()
        for entry in old {
            switch entry {
            case .question(let text): addQuestion(text)
            case .answer(let text): addAnswer(text)
            case .note(let text): addNote(text)
            case .attachment(let text): addAttachment(text)
            }
        }
    }

    /// A line about something that was sent along with the question after it.
    func addAttachment(_ text: String) {
        entries.append(.attachment(text))
        startLine()
        add(
            style.configuration.attachmentMarker + "\t" + style.drawable(text),
            color: style.dimmed, marked: true)
    }

    func addQuestion(_ text: String) {
        entries.append(.question(text))
        latestAnswer = ""
        startLine()
        // A line separator keeps pasted lines in one paragraph, so they stay aligned.
        let lines = text.replacingOccurrences(of: "\n", with: "\u{2028}")
        add(
            style.configuration.questionMarker + "\t" + lines, color: style.dimmed,
            marked: true)
    }

    /// Adds the next piece of the answer. The first piece gets the marker.
    func addAnswer(_ piece: String) {
        let isFirst = latestAnswer.isEmpty
        // Leading blank lines would leave the marker on a line of its own.
        let piece = isFirst ? String(piece.drop(while: \.isWhitespace)) : piece
        guard !piece.isEmpty else { return }
        if case .answer(let start) = entries.last {
            entries[entries.count - 1] = .answer(start + piece)
        } else {
            entries.append(.answer(piece))
        }
        if isFirst {
            startLine()
            add(
                style.configuration.answerMarker + "\t", color: style.accent,
                marked: true)
        }
        // Only the first paragraph has a marker; the rest are indented to match it.
        var marked = !latestAnswer.contains("\n")
        latestAnswer += piece
        let color = style.color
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
        entries.append(.note(text))
        startLine()
        add(text, color: style.accent, marked: false)
    }

    private func startLine() {
        if !isEmpty, !view.string.hasSuffix("\n") {
            add("\n", color: .clear, marked: false)
        }
    }

    private func add(_ text: String, color: NSColor, marked: Bool) {
        var attributes = style.attributes
        attributes[.foregroundColor] = color
        attributes[.paragraphStyle] = marked ? style.markedParagraph : style.indentedParagraph
        view.append(NSAttributedString(string: text, attributes: attributes))
    }
}
