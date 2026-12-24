import AppKit

/// The blinking typing cursor: a plain thin bar.
final class CaretView: NSView {
    init(height: Double) {
        super.init(frame: NSRect(x: 0, y: 0, width: 2, height: height))
        wantsLayer = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    var color: NSColor = .white {
        didSet { layer?.backgroundColor = color.cgColor }
    }

    /// Starts a hard on/off blink, beginning with "on" so it stays solid while typing.
    func restartBlinking() {
        let blink = CAKeyframeAnimation(keyPath: "opacity")
        blink.values = [1, 0]
        blink.keyTimes = [0, 0.5, 1]
        blink.calculationMode = .discrete
        blink.duration = 1
        blink.repeatCount = .infinity
        layer?.add(blink, forKey: "blink")
    }
}
