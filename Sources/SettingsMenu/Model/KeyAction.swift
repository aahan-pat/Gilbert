import PromptBox

/// Something that has its own key.
enum KeyAction: CaseIterable {
    case open, cat, send, close, newConversation, settings

    var label: String {
        switch self {
        case .open: "Open or hide Gilbert"
        case .cat: "Show or hide cat"
        case .send: "Send"
        case .close: "Stop or close"
        case .newConversation: "New conversation"
        case .settings: "Open settings"
        }
    }

    var path: WritableKeyPath<Settings, String> {
        switch self {
        case .open: \.shortcut
        case .cat: \.catKey
        case .send: \.sendKey
        case .close: \.closeKey
        case .newConversation: \.newKey
        case .settings: \.settingsKey
        }
    }

    /// Whether its key works in every app, not only in the chat.
    private var worksEverywhere: Bool { self == .open || self == .cat }

    /// Why a key can't be used for this, or nil if it can.
    func problem(with shortcut: Shortcut, in settings: Settings) -> String? {
        if worksEverywhere, !shortcut.worksEverywhere {
            return "Hold Control, Option or Command too"
        }
        if shortcut.isForEditing { return "\(shortcut.name) is needed for editing" }
        let other = KeyAction.allCases.first {
            $0 != self && Shortcut(settings[keyPath: $0.path]) == shortcut
        }
        return other.map { "Already used for: \($0.label)" }
    }
}
