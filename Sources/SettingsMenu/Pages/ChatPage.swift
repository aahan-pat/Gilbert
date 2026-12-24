import SwiftUI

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
