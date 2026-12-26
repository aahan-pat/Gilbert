/// Highlighted text that goes along with a question.
public struct Highlight: Equatable, Sendable {
    public let text: String
    /// True if the text was longer than the limit and only the start was kept.
    public let isCut: Bool

    /// Nil if there is nothing but blank space.
    public init?(_ text: String, limit: Int) {
        // Pictures inside text show up as this placeholder character.
        let text = text.replacing("\u{FFFC}", with: "")
        guard let start = text.firstIndex(where: { !$0.isWhitespace }),
            let end = text.lastIndex(where: { !$0.isWhitespace })
        else { return nil }
        let trimmed = text[start...end]
        self.text = String(trimmed.prefix(limit))
        isCut = self.text.count < trimmed.count
    }

    /// One short line, such as: "The mitochondria..." 42 words
    public var summary: String {
        let words = text.split(whereSeparator: \.isWhitespace)
        let line = words.prefix(20).joined(separator: " ")
        let start = line.prefix(18)
        let isShort = words.count <= 20 && start.count == line.count
        let quote = isShort ? "\"\(line)\"" : "\"\(start)...\""
        if isCut { return "\(quote) first \(words.count) words" }
        return isShort ? quote : "\(quote) \(words.count) \(words.count == 1 ? "word" : "words")"
    }

    /// What Claude receives: the highlighted text, labeled, and then the question.
    public func message(with question: String) -> String {
        """
        <highlighted_text>
        \(text)
        </highlighted_text>
        \(isCut ? "(Only the start is included, because it was too long.)\n" : "")
        \(question)
        """
    }
}
