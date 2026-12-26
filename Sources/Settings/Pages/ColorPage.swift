import SwiftUI

struct ColorPage: View {
    @ObservedObject var store: SettingsStore

    var body: some View {
        ColorRow(
            label: "Text",
            choices: ["#FFFFFF", "#FFF3D6", "#FFD6DC", "#D3F5DF", "#CFE8FF", "#1A1A1A"],
            hex: $store.settings.textColor)
        ColorRow(
            label: "Accent",
            choices: ["#FFB5BF", "#FFB27A", "#FFE07A", "#8FE8A8", "#86CCFF", "#C3A6FF"],
            hex: $store.settings.accentColor)
        ColorRow(
            label: "Commands, like /new",
            choices: ["#5CB3FF", "#4FD1D9", "#8FE8A8", "#FFE07A", "#FFB27A", "#C3A6FF"],
            hex: $store.settings.commandColor)
        Row(label: "Faded text") {
            PixelStepper(
                value: $store.settings.dimmedOpacity, range: 0.1...1, step: 0.05, format: percent)
        }
        Row(label: "Glow") {
            PixelStepper(
                value: $store.settings.glowStrength, range: 0...1, step: 0.1, format: percent)
        }
    }

    private func percent(_ value: Double) -> String { "\(Int((value * 100).rounded()))%" }
}
