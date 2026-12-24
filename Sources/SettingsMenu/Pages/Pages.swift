import PromptBox
import SwiftUI

struct CatPage: View {
    @ObservedObject var store: SettingsStore

    var body: some View {
        Row(label: "Show cat") {
            PixelSwitch(label: "Show cat", isOn: $store.settings.showsImage)
        }
        Row(label: "Size") {
            PixelStepper(value: $store.settings.imageScale, range: 0.5...5, step: 0.25) {
                "\($0.formatted())x"
            }
        }
        Row(label: "Keep pixels sharp") {
            PixelSwitch(label: "Keep pixels sharp", isOn: $store.settings.isPixelArt)
        }
        Row(label: "Distance across") {
            PixelStepper(value: $store.settings.distanceRight, range: 0...120, step: 2)
        }
        Row(label: "Distance down") {
            PixelStepper(value: $store.settings.distanceBelow, range: 0...120, step: 2)
        }
        Row(label: "Speed") {
            PixelStepper(value: $store.settings.chaseSpeed, range: 25...800, step: 25)
        }
        Row(label: "Steadiness") {
            PixelStepper(value: $store.settings.steadiness, range: 4...60, step: 2)
        }
    }
}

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
                value: Binding(get: { store.settings.font }, set: choose))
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
}

struct ChatPage: View {
    @ObservedObject var store: SettingsStore

    var body: some View {
        Row(label: "Show plan usage") {
            PixelSwitch(label: "Show plan usage", isOn: $store.settings.showsUsage)
        }
        Row(label: "Use highlighted text") {
            PixelSwitch(
                label: "Use highlighted text", isOn: $store.settings.usesHighlightedText)
        }
        Row(label: "Highlight limit") {
            PixelStepper(
                value: $store.settings.highlightLimit.asDouble, range: 1000...50000, step: 1000)
        }
        Row(label: "Symbols: ask, answer, highlight") {
            PixelField(label: "Question symbol", text: $store.settings.questionMarker, limit: 2)
                .frame(width: 40)
            PixelField(label: "Answer symbol", text: $store.settings.answerMarker, limit: 2)
                .frame(width: 40)
            PixelField(label: "Highlight symbol", text: $store.settings.highlightMarker, limit: 2)
                .frame(width: 40)
        }
        Labeled("Waiting words") {
            PixelField(label: "Waiting words", text: $store.settings.waitingWords)
        }
        Labeled("If Claude isn't working") {
            PixelField(label: "Error message", text: $store.settings.errorMessage)
        }
    }
}

struct KeysPage: View {
    @ObservedObject var store: SettingsStore
    @Environment(\.theme) private var theme

    var body: some View {
        ForEach(KeyAction.allCases, id: \.self) { action in
            let isRecording = store.recording == action
            Row(label: action.label) {
                PixelButton(title: isRecording ? "Press a key" : name(action), isOn: isRecording) {
                    store.shortcutProblem = nil
                    store.recording = isRecording ? nil : action
                }
            }
        }
        Text(store.shortcutProblem ?? "Click a key to change it.")
            .foregroundStyle(store.shortcutProblem == nil ? theme.faded : theme.accent)
            .padding(.top, 8)
    }

    private func name(_ action: KeyAction) -> String {
        let text = store.settings[keyPath: action.path]
        return Shortcut(text)?.name ?? text
    }
}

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
        Labeled("Personality and instructions") {
            TextEditor(text: $store.settings.instructions)
                .scrollContentBackground(.hidden)
                .foregroundStyle(theme.ink)
                .tint(theme.accent)
                .padding(6)
                .frame(height: 150)
                .background(PixelBox(step: 2).fill(theme.raised))
                .accessibilityLabel("Personality and instructions")
        }
    }

    private func names(_ values: [String]) -> [(String, String)] {
        values.map { ($0, $0.capitalized) }
    }
}

/// A label above a wide control.
private struct Labeled<Control: View>: View {
    let label: String
    let control: Control
    @Environment(\.theme) private var theme

    init(_ label: String, @ViewBuilder control: () -> Control) {
        self.label = label
        self.control = control()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).foregroundStyle(theme.ink)
            control
        }
    }
}

private func percent(_ value: Double) -> String { "\(Int((value * 100).rounded()))%" }

extension Int {
    fileprivate var asDouble: Double {
        get { Double(self) }
        set { self = Int(newValue) }
    }
}
