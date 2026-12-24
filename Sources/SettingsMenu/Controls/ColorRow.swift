import PromptBox
import SwiftUI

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
