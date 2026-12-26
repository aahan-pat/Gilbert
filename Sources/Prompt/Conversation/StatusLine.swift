import AppKit

/// The animated line shown while waiting for an answer: "* Pondering... 3s esc to stop".
@MainActor
final class StatusLine {
    let view: PixelTextView
    private var style: TextStyle
    private var words: [String]
    private var word = ""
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

    func use(style: TextStyle, words: [String]) {
        self.style = style
        self.words = words
        if timer != nil { draw() }
    }

    func start() {
        stop()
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
            style: style))
    }

    static func text(
        mark: String, word: String, seconds: Int, style: TextStyle
    ) -> NSAttributedString {
        var attributes = style.attributes
        attributes[.paragraphStyle] = style.markedParagraph
        attributes[.foregroundColor] = style.accent
        let text = NSMutableAttributedString(
            string: "\(mark)\t\(word)...", attributes: attributes)
        attributes[.foregroundColor] = style.dimmed
        let key = style.configuration.keys.close?.text
        let hint = key.map { " \($0 == "escape" ? "esc" : $0) to stop" } ?? ""
        text.append(NSAttributedString(string: " \(seconds)s\(hint)", attributes: attributes))
        return text
    }
}
