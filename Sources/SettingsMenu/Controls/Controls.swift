import PromptBox
import SwiftUI

/// A label on the left and a control on the right.
struct Row<Control: View>: View {
    let label: String
    @ViewBuilder let control: Control
    @Environment(\.theme) private var theme

    var body: some View {
        HStack(spacing: 8) {
            Text(label).foregroundStyle(theme.ink)
            Spacer(minLength: 8)
            control
        }
        .frame(minHeight: 28)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
    }
}

struct PixelButton: View {
    let title: String
    var isOn = false
    /// What a screen reader says, for buttons that only show a symbol.
    var spoken: String?
    let action: () -> Void
    @Environment(\.theme) private var theme
    @Stored private var isHovered = false

    var body: some View {
        Button(action: action) {
            Text(title)
                .foregroundStyle(isOn ? theme.onAccent : theme.ink)
                .padding(.horizontal, 10)
                .frame(minWidth: 28, minHeight: 26)
                .background(
                    PixelBox(step: 2)
                        .fill(isOn ? theme.accent : theme.raised)
                        .brightness(isHovered && !isOn ? 0.06 : 0))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .accessibilityLabel(spoken ?? title)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// A square knob that slides between off and on.
struct PixelSwitch: View {
    let label: String
    @Binding var isOn: Bool
    @Environment(\.theme) private var theme

    var body: some View {
        Button { isOn.toggle() } label: {
            HStack(spacing: 8) {
                Text(isOn ? "On" : "Off").foregroundStyle(isOn ? theme.ink : theme.faded)
                PixelBox(step: 2)
                    .fill(isOn ? theme.accent : theme.raised)
                    .frame(width: 44, height: 24)
                    .overlay(alignment: isOn ? .trailing : .leading) {
                        Rectangle()
                            .fill(isOn ? theme.onAccent : theme.faded)
                            .frame(width: 14, height: 14)
                            .padding(5)
                    }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityValue(isOn ? "On" : "Off")
    }
}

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

/// Arrows that go through a list, one choice at a time.
struct PixelPicker: View {
    let choices: [(value: String, name: String)]
    @Binding var value: String
    @Environment(\.theme) private var theme

    var body: some View {
        HStack(spacing: 4) {
            PixelButton(title: "<", spoken: "Previous") { move(-1) }
            Text(choices.first { $0.value == value }?.name ?? value)
                .foregroundStyle(theme.ink)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(width: 118)
            PixelButton(title: ">", spoken: "Next") { move(1) }
        }
    }

    private func move(_ direction: Int) {
        guard !choices.isEmpty else { return }
        let count = choices.count
        let index = choices.firstIndex { $0.value == value } ?? (direction > 0 ? -1 : 0)
        value = choices[(index + direction + count) % count].value
    }
}

struct PixelField: View {
    let label: String
    @Binding var text: String
    var limit = 200
    @Environment(\.theme) private var theme

    var body: some View {
        TextField("", text: $text)
            .textFieldStyle(.plain)
            .foregroundStyle(theme.ink)
            .tint(theme.accent)
            .padding(.horizontal, 8)
            .frame(height: 26)
            .background(PixelBox(step: 2).fill(theme.raised))
            .onChange(of: text) { if text.count > limit { text = String(text.prefix(limit)) } }
            .accessibilityLabel(label)
    }
}

/// A row of ready-made colors, and a field for any other.
struct ColorRow: View {
    let label: String
    let choices: [String]
    @Binding var hex: String
    @Stored private var typed = ""
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).foregroundStyle(theme.ink)
            HStack(spacing: 4) {
                ForEach(choices, id: \.self) { choice in
                    Button { hex = choice } label: {
                        Rectangle()
                            .fill(Color(nsColor: NSColor(hex: choice) ?? .clear))
                            .frame(width: 20, height: 20)
                            .padding(3)
                            .background(Rectangle().fill(choice == hex ? theme.ink : theme.raised))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(label) \(choice)")
                    .accessibilityAddTraits(choice == hex ? .isSelected : [])
                }
                Spacer(minLength: 4)
                PixelField(label: "\(label) code", text: $typed, limit: 7).frame(width: 92)
            }
        }
        .onAppear { typed = hex }
        .onChange(of: hex) { if NSColor(hex: typed)?.hex != hex { typed = hex } }
        .onChange(of: typed) { if let color = NSColor(hex: typed) { hex = color.hex } }
    }
}
