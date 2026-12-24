import SwiftUI

/// One line of text to type in.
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
