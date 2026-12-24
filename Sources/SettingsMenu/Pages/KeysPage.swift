import PromptBox
import SwiftUI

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
