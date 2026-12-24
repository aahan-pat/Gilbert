import SwiftUI

struct TextPage: View {
    @ObservedObject var store: SettingsStore

    /// Sizes and line heights that suit the included fonts.
    static let sizes = [
        "m5x7": (24.0, 26.0), "Tiny5-Regular": (16.0, 20.0), "DotGothic16-Regular": (16.0, 22.0),
    ]

    var body: some View {
        Row(label: "Font") {
            PixelPicker(
                choices: store.fonts.map { ($0, $0.replacing("-Regular", with: "")) }
                    + [("", "Standard")],
                value: Binding(get: { store.settings.font }, set: { choose($0) }))
        }
        Row(label: "Size") {
            PixelStepper(value: $store.settings.fontSize, range: 8...72, step: 1)
        }
        Row(label: "Line height") {
            PixelStepper(value: $store.settings.lineHeight, range: 10...90, step: 1)
        }
        Row(label: "Width") {
            PixelStepper(value: $store.settings.textWidth, range: 160...800, step: 20)
        }
        Row(label: "Lines shown") {
            PixelStepper(value: $store.settings.maxLines.asDouble, range: 2...30, step: 1)
        }
        Row(label: "Follow the cursor") {
            PixelSwitch(label: "Follow the cursor", isOn: $store.settings.followsCursor)
        }
    }

    /// Fonts look right at very different sizes, so those change along with the font.
    private func choose(_ font: String) {
        var settings = store.settings
        settings.font = font
        if font == store.defaults.font {
            settings.fontSize = store.defaults.fontSize
            settings.lineHeight = store.defaults.lineHeight
        } else {
            (settings.fontSize, settings.lineHeight) = Self.sizes[font] ?? (16, 20)
        }
        store.settings = settings
    }
}
