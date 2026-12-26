import SwiftUI

struct ClaudePage: View {
    @ObservedObject var store: SettingsStore
    @Environment(\.theme) private var theme

    var body: some View {
        Row(label: "Model") {
            PixelPicker(choices: names(["haiku", "sonnet", "opus"]), value: $store.settings.model)
        }
        Row(label: "Thinking") {
            PixelPicker(
                choices: [
                    ("low", "Low"), ("medium", "Medium"), ("high", "High"), ("xhigh", "Very high"),
                    ("max", "Max"),
                ], value: $store.settings.effort)
        }
        Row(label: "Close Claude when quiet for") {
            PixelStepper(
                value: $store.settings.quietMinutes.asDouble, range: 1...120, step: 1
            ) { "\(Int($0)) min" }
        }
        Row(label: "See my Claude sessions") {
            PixelSwitch(label: "See my Claude sessions", isOn: $store.settings.seesSessions)
        }
        Labeled("Personality and instructions") {
            TextEditor(text: $store.settings.instructions)
                .scrollContentBackground(.hidden)
                .foregroundStyle(theme.ink)
                .tint(theme.accent)
                .padding(6)
                .frame(height: 114)
                .background(PixelBox(step: 2).fill(theme.raised))
                .accessibilityLabel("Personality and instructions")
        }
    }

    private func names(_ values: [String]) -> [(String, String)] {
        values.map { ($0, $0.capitalized) }
    }
}
