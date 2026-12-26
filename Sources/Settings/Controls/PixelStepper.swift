import SwiftUI

/// Minus and plus around a number. Hold to keep going.
struct PixelStepper: View {
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    var format: (Double) -> String = { $0.formatted(.number.precision(.fractionLength(0...2))) }
    @Environment(\.theme) private var theme

    var body: some View {
        HStack(spacing: 4) {
            PixelButton(title: "-", spoken: "Less") { move(-1) }
                .buttonRepeatBehavior(.enabled)
                .opacity(value > range.lowerBound ? 1 : 0.4)
            Text(format(value)).foregroundStyle(theme.ink).frame(width: 64)
            PixelButton(title: "+", spoken: "More") { move(1) }
                .buttonRepeatBehavior(.enabled)
                .opacity(value < range.upperBound ? 1 : 0.4)
        }
    }

    private func move(_ direction: Double) {
        value = Self.next(value, direction: direction, step: step, range: range)
    }

    /// Lands on multiples of the step, even when starting between two of them.
    static func next(
        _ value: Double, direction: Double, step: Double, range: ClosedRange<Double>
    ) -> Double {
        let steps = value / step
        let tiny = 0.001
        let target =
            direction > 0 ? (steps + tiny).rounded(.down) + 1 : (steps - tiny).rounded(.up) - 1
        let rounded = (target * step * 1000).rounded() / 1000
        return min(max(rounded, range.lowerBound), range.upperBound)
    }
}

extension Int {
    /// Lets a stepper change a whole number.
    var asDouble: Double {
        get { Double(self) }
        set { self = Int(newValue) }
    }
}
