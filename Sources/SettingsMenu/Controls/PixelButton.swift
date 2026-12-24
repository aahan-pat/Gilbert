import SwiftUI

/// A button that can be shown as switched on, such as the current tab.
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
