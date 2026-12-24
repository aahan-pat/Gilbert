import AppKit
import PromptBox
import SelectedText
import SettingsMenu

/// Picks up the text highlighted in other apps and adds it to the next question.
@MainActor
final class Highlights {
    private let promptBox: PromptBox
    private let store: SettingsStore
    private let problems: Problems
    /// Goes with the next question.
    private var next: Highlight?
    /// Already part of this conversation, so it isn't sent again while still highlighted.
    private var sent: Highlight?
    private var looking: Task<Void, Never>?

    init(promptBox: PromptBox, store: SettingsStore, problems: Problems) {
        self.promptBox = promptBox
        self.store = store
        self.problems = problems
        promptBox.onRemoveAttachment = { [weak self] in self?.next = nil }
    }

    /// Explains how to allow reading highlighted text, if that's still needed.
    func checkPermission() {
        guard store.settings.usesHighlightedText, !SelectionReader.isAllowed else {
            return problems.clear(.highlights)
        }
        SelectionReader.askForPermission()
        problems.report(
            "To use highlighted text, add \(SelectionReader.permissionHolder) to "
                + "\(SelectionReader.settingsPage) in System Settings, then restart Gilbert.",
            from: .highlights, fix: SelectionReader.openSettingsPage)
    }

    /// Notes what's highlighted, to go with the next question. Call this before the
    /// textbox takes the keyboard.
    func pickUp() {
        looking?.cancel()
        if !store.settings.usesHighlightedText { problems.clear(.highlights) }
        guard store.settings.usesHighlightedText, !promptBox.isAnswering else { return }
        let app = NSWorkspace.shared.frontmostApplication
        let name = app?.localizedName ?? "this app"
        promptBox.notice = nil
        var found: String?
        let result = SelectionReader.read()
        if result != .notAllowed { problems.clear(.highlights) }
        switch result {
        case .text(let text):
            found = text
        case .nothing:
            print("No highlighted text found in \(name).")
        case .notReady:
            if let app { keepLooking(in: app.processIdentifier, name: name) }
        case .notAllowed:
            promptBox.notice =
                "Can't see highlighted text in \(name). Allow it for "
                + "\(SelectionReader.permissionHolder) in \(SelectionReader.settingsPage)."
        }
        if !attach(found), !promptBox.hasConversation { next = nil }
        promptBox.attachment = next?.summary
    }

    /// The question as Claude receives it, with the highlighted text if there is any.
    func message(with question: String) -> String {
        looking?.cancel()
        guard let highlight = next else { return question }
        sent = highlight
        next = nil
        return highlight.message(with: question)
    }

    /// Lets text that was already sent be sent again.
    func forgetSent() {
        sent = nil
    }

    /// Returns false if there's nothing new to attach.
    private func attach(_ text: String?) -> Bool {
        guard let text, let found = Highlight(text, limit: store.settings.highlightLimit),
            found != sent
        else { return false }
        next = found
        promptBox.attachment = found.summary
        return true
    }

    /// Chrome and similar apps need a moment the first time. The textbox is open meanwhile.
    private func keepLooking(in process: pid_t, name: String) {
        looking = Task { [weak self] in
            for _ in 0..<20 {
                try? await Task.sleep(for: .milliseconds(100))
                guard !Task.isCancelled else { return }
                if case .text(let text) = SelectionReader.read(from: process) {
                    _ = self?.attach(text)
                    return
                }
            }
            print("No highlighted text found in \(name).")
        }
    }
}
