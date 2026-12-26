import Assistant
import Prompt
import Settings

/// Passes questions from the textbox to Claude, and answers back.
@MainActor
final class Chat {
    let assistant: ClaudeCode
    let highlights: Highlights
    /// What a command asked to see. It stays above the typing line until the next question.
    enum Details {
        case usage
        case agents(String)
    }
    var details: Details?

    private let promptBox: PromptBox
    private let store: SettingsStore
    private let problems: Problems
    private var answering: Task<Void, Never>?
    /// Stopping, resetting and preparing happen in order, before the next question is sent.
    private var upkeep: Task<Void, Never>?
    /// As of the latest answer.
    private var usage = Usage()

    init(promptBox: PromptBox, store: SettingsStore, problems: Problems) {
        self.promptBox = promptBox
        self.store = store
        self.problems = problems
        assistant = ClaudeCode(configuration: store.settings.claude)
        highlights = Highlights(promptBox: promptBox, store: store, problems: problems)
        promptBox.onSubmit = { [weak self] in self?.ask($0) }
        promptBox.onStop = { [weak self] in self?.stop() }
        promptBox.onEnd = { [weak self] in self?.end() }
        promptBox.onShowUsage = { [weak self] in
            guard let self else { return }
            if case .usage = details { details = nil } else { details = .usage }
            showUsage()
        }
        promptBox.onShowAgents = { [weak self] in self?.showAgents() }
    }

    // MARK: - Asking

    private func ask(_ question: String) {
        let message = highlights.message(with: question)
        details = nil
        showUsage()
        answering = Task { [assistant, promptBox, upkeep] in
            await upkeep?.value
            guard !Task.isCancelled else { return }
            do {
                for try await piece in await assistant.ask(message) {
                    guard !Task.isCancelled else { return }
                    promptBox.appendAnswer(piece)
                }
                await refreshUsage()
                guard !Task.isCancelled else { return }
                promptBox.finishAnswer()
                problems.clear(.claude)
            } catch {
                await refreshUsage()
                guard !Task.isCancelled else { return }
                highlights.forgetSent()  // It may not have arrived, so allow it again.
                problems.report(
                    "Claude isn't working: \(error.localizedDescription)", from: .claude)
                promptBox.finishAnswer(note: store.settings.errorMessage)
            }
        }
    }

    private func stop() {
        answering?.cancel()
        answering = nil
        afterUpkeep { [weak self] in
            await $0.stop()
            await self?.refreshUsage()
        }
    }

    /// Forgets the conversation.
    private func end() {
        answering?.cancel()
        answering = nil
        highlights.forgetSent()
        details = nil
        afterUpkeep { [weak self] in
            await $0.reset()
            await self?.refreshUsage()
        }
        // After /new the textbox is still open, so get the next conversation ready.
        if promptBox.isVisible { prepare() }
    }

    // MARK: - Upkeep

    /// Gets Claude ready, so the first question doesn't have to wait.
    func prepare() {
        afterUpkeep { await $0.prepare() }
    }

    /// Uses changed settings from the next question on.
    func configure(_ configuration: ClaudeCode.Configuration) {
        afterUpkeep { await $0.configure(configuration) }
        if promptBox.isVisible { prepare() }
    }

    private func afterUpkeep(_ work: @escaping @Sendable (ClaudeCode) async -> Void) {
        upkeep = Task { [assistant, upkeep] in
            await upkeep?.value
            await work(assistant)
        }
    }

    // MARK: - Agents

    /// Lists the user's Claude Code sessions, if that's turned on.
    private func showAgents() {
        guard store.settings.seesSessions else {
            details = .agents("Turn on \"See my Claude sessions\" in /settings, under Claude.")
            return showUsage()
        }
        Task {
            let text: String
            do {
                text = ClaudeSession.summary(of: try await assistant.sessions())
            } catch {
                text = "I can't list your sessions. \(error.localizedDescription)"
            }
            // A question may have been asked in the meantime.
            guard promptBox.isVisible, !promptBox.isAnswering else { return }
            details = .agents(text)
            showUsage()
        }
    }

    // MARK: - Usage

    func showUsage() {
        if case .usage = details {
            promptBox.usage = .init(usage.details(), tone: .normal)
        } else if case .agents(let text) = details {
            promptBox.usage = .init(text, tone: .normal)
        } else if store.settings.showsUsage, let summary = usage.summary() {
            promptBox.usage = .init(summary, tone: usage.isNearLimit() ? .warning : .faded)
        } else {
            promptBox.usage = nil
        }
    }

    private func refreshUsage() async {
        usage = await assistant.usage
        showUsage()
    }
}
