import AppKit

/// The animated line shown while waiting for an answer: "* Pondering... 3s esc to stop".
@MainActor
final class StatusLine {
    let view: PixelTextView
    private let style: TextStyle
    private let words: [String]
    private var word = ""
    private var dark = true
    private var started = Date()
    private var frame = 0
    private var timer: Timer?

    init(style: TextStyle, words: [String], wrapWidth: Double, inset: Double) {
        self.style = style
        self.words = words
        view = PixelTextView(wrapWidth: wrapWidth, inset: inset, editable: false)
        view.isSelectable = false
        view.isHidden = true
    }

    func start(dark: Bool) {
        stop()
        self.dark = dark
        word = words.randomElement() ?? "Thinking"
        started = Date()
        frame = 0
        view.isHidden = false
        draw()
        let timer = Timer(timeInterval: 0.2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.frame += 1
                self?.draw()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        view.isHidden = true
    }

    private func draw() {
        let still = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let marks = style.configuration.waitingMarkers
        let mark =
            still || marks.isEmpty ? style.configuration.answerMarker : marks[frame % marks.count]
        view.show(Self.text(
            mark: mark, word: word, seconds: Int(Date().timeIntervalSince(started)),
            style: style, dark: dark))
    }

    static func text(
        mark: String, word: String, seconds: Int, style: TextStyle, dark: Bool
    ) -> NSAttributedString {
        var attributes = style.attributes(dark: dark)
        attributes[.paragraphStyle] = style.markedParagraph
        attributes[.foregroundColor] = style.accent(dark: dark)
        let text = NSMutableAttributedString(
            string: "\(mark)\t\(word)...", attributes: attributes)
        attributes[.foregroundColor] = style.dimmed(dark: dark)
        text.append(NSAttributedString(string: " \(seconds)s esc to stop", attributes: attributes))
        return text
    }
}
