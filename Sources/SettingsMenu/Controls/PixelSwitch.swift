import SwiftUI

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
