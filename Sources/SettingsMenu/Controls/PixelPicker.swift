import SwiftUI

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
