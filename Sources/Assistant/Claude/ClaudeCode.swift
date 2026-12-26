import Foundation

/// Answers questions using the Claude Code app on this Mac and its existing sign-in.
///
/// One Claude Code process stays open per conversation and remembers it. If the process
/// ends while the conversation is still open, the next question resumes it.
public actor ClaudeCode: Assistant {
    public struct Configuration: Sendable, Equatable {
        /// Places to look for Claude Code, in order. "~" means the home folder.
        public var locations = ["~/.local/bin/claude"]
        public var model = "sonnet"
        /// How much Claude thinks first: low, medium, high, xhigh or max.
        public var effort = "low"
        /// Tells Claude who it is and how to answer.
        public var instructions = ""
        /// How long Claude Code stays open without being used.
        public var idleTime = Duration.seconds(600)

        public init() {}
    }

    private struct Question {
        let answer: AsyncThrowingStream<String, Error>.Continuation
        var hasText = false
    }

    private var configuration: Configuration
    /// True if the open process was started with an older configuration.
    private var isOutdated = false
    /// As of the latest answer.
    public private(set) var usage = Usage()
    private let folder: URL
    private let environment: [String: String]
    private let saved: SavedConversations

    private var conversation = UUID()
    private var process: ChildProcess?
    /// The question being answered. Nil once it's stopped, even if Claude is still busy.
    private var question: Question?
    /// True from sending a question until Claude Code reports that it finished.
    private var isBusy = false
    private var limitResetsAt: Date?
    private var limitIsReached = false
    private var idleTimer: Task<Void, Never>?

    public init(configuration: Configuration) {
        self.init(
            configuration: configuration,
            folder: .applicationSupportDirectory.appending(path: "Gilbert"),
            environment: ProcessInfo.processInfo.environment)
    }

    /// - Parameter folder: Where Gilbert keeps its own files.
    init(configuration: Configuration, folder: URL, environment: [String: String]) {
        self.configuration = configuration
        self.folder = folder
        self.environment = Self.cleaned(environment)
        let claudeFolder =
            environment["CLAUDE_CONFIG_DIR"].map { URL(filePath: $0) }
            ?? .homeDirectory.appending(path: ".claude")
        saved = SavedConversations(
            notes: folder.appending(path: "Open Conversations"),
            projects: claudeFolder.appending(path: "projects"))
        saved.deleteLeftovers()
    }

    /// Changes the settings from the next question on. The conversation carries on.
    public func configure(_ configuration: Configuration) {
        guard configuration != self.configuration else { return }
        self.configuration = configuration
        isOutdated = process != nil
    }

    // MARK: - Assistant

    public func prepare() async {
        if !isBusy { await closeIfOutdated() }
        // A problem here will come up again, and be shown, when a question is asked.
        _ = try? startIfNeeded()
        restartIdleTimer()
    }

    public func ask(_ text: String) async -> AsyncThrowingStream<String, Error> {
        if isBusy { await stop() }
        await closeIfOutdated()
        idleTimer?.cancel()
        let (stream, continuation) = AsyncThrowingStream<String, Error>.makeStream()
        question = Question(answer: continuation)
        limitIsReached = false
        do {
            do {
                try startIfNeeded().send(Self.message(text))
            } catch let error as AssistantError {
                throw error
            } catch {
                // It ended while idle and we hadn't noticed yet, so use a new one.
                await endProcess()
                try startIfNeeded().send(Self.message(text))
            }
            isBusy = true
        } catch {
            finish(throwing: error as? AssistantError ?? .unexpected("\(error)"))
        }
        return stream
    }

    public func stop() async {
        finish()
        guard isBusy, let process else { return }
        try? process.send(Self.interrupt)
        // Normally instant. If not, end the process; the next question resumes.
        let deadline = ContinuousClock.now + .seconds(1)
        while isBusy, self.process === process, ContinuousClock.now < deadline {
            try? await Task.sleep(for: .milliseconds(10))
        }
        if isBusy, self.process === process { await killProcess() }
        restartIdleTimer()
    }

    public func reset() async {
        finish()
        idleTimer?.cancel()
        if isBusy { await killProcess() } else { await endProcess() }
        saved.delete(conversation)
        conversation = UUID()
        usage.conversation = nil
    }

    // MARK: - Other sessions

    /// The user's own Claude Code sessions, without Gilbert's. Nothing is sent to Claude.
    public func sessions() async throws -> [ClaudeSession] {
        let program = try findProgram()
        try FileManager.default.createDirectory(
            at: workingFolder, withIntermediateDirectories: true)
        let listing = try ChildProcess(
            executable: program, arguments: ["agents", "--json", "--all"],
            environment: environment, folder: workingFolder)
        let timeout = Task {
            try await Task.sleep(for: .seconds(5))
            await listing.kill()
        }
        defer { timeout.cancel() }
        var output = Data()
        for await line in listing.lines { output += line + Data("\n".utf8) }
        guard let all = try? ClaudeSession.list(from: output) else {
            throw AssistantError.unexpected("Updating Claude Code may help.")
        }
        let own = workingFolder.resolvingSymlinksInPath().path
        return all.filter { $0.folder.resolvingSymlinksInPath().path != own }
    }

    // MARK: - Process

    @discardableResult
    private func startIfNeeded() throws -> ChildProcess {
        if let process, process.isRunning { return process }
        let program = try findProgram()
        try FileManager.default.createDirectory(
            at: workingFolder, withIntermediateDirectories: true)
        try saved.note(conversation)
        let process = try ChildProcess(
            executable: program,
            arguments: Self.arguments(
                configuration, conversation: conversation, resume: saved.exists(conversation)),
            environment: environment, folder: workingFolder)
        self.process = process
        isBusy = false
        Task {
            for await line in process.lines {
                guard let event = ClaudeCodeEvent(line: line) else { continue }
                await handle(event, from: process)
            }
            ended(process)
        }
        return process
    }

    private func findProgram() throws -> URL {
        let places = configuration.locations.map { ($0 as NSString).expandingTildeInPath }
        guard let path = places.first(where: FileManager.default.isExecutableFile(atPath:))
        else { throw AssistantError.notInstalled }
        return URL(filePath: path)
    }

    /// An empty folder of its own, so Claude Code isn't looking at anyone's project.
    private var workingFolder: URL { folder.appending(path: "Claude Code") }

    private func closeIfOutdated() async {
        guard isOutdated else { return }
        isOutdated = false
        await endProcess()
    }

    private func endProcess() async {
        let ending = process
        process = nil
        isBusy = false
        await ending?.close()
    }

    private func killProcess() async {
        let ending = process
        process = nil
        isBusy = false
        await ending?.kill()
    }

    private func restartIdleTimer() {
        idleTimer?.cancel()
        idleTimer = Task { [idleTime = configuration.idleTime] in
            try? await Task.sleep(for: idleTime)
            guard !Task.isCancelled, !isBusy else { return }
            await endProcess()
        }
    }

    // MARK: - Output

    private func handle(_ event: ClaudeCodeEvent, from source: ChildProcess) async {
        guard source === process else { return }  // From one that was replaced.
        switch event {
        case .text(let text):
            question?.hasText = true
            question?.answer.yield(text)
        case .started(let apiKeySource):
            guard let apiKeySource, apiKeySource != "none" else { return }
            finish(throwing: .usesAPIKey)
            await killProcess()
        case .retrying(let attempt, let status):
            // Claude Code would keep trying for minutes.
            guard attempt >= (status == nil ? 3 : 5) else { return }
            finish(throwing: status == nil ? .offline : .busy)
            await killProcess()
        case .limit(let isReached, let resetsAt, let fiveHours, let week):
            limitIsReached = isReached
            limitResetsAt = resetsAt
            usage.fiveHours = fiveHours
            usage.week = week
        case .finished(let text, let isError, let status, let size, let sizeLimit):
            isBusy = false
            if let size {
                usage.conversation = size
                usage.conversationLimit = sizeLimit
            }
            restartIdleTimer()
            if isError {
                finish(throwing: problem(text: text ?? "", status: status))
            } else if question?.hasText == false {
                guard let text, !text.isEmpty else { return finish(throwing: .noAnswer) }
                question?.answer.yield(text)
                finish()
            } else {
                finish()
            }
        }
    }

    private func ended(_ source: ChildProcess) {
        guard source === process else { return }
        process = nil
        isBusy = false
        finish(throwing: .unexpected("Claude Code ended early."))
    }

    private func finish(throwing error: AssistantError? = nil) {
        question?.answer.finish(throwing: error)
        question = nil
    }

    private func problem(text: String, status: Int?) -> AssistantError {
        if status == 401 || text.localizedCaseInsensitiveContains("/login") { return .signedOut }
        if limitIsReached { return .limitReached(resetsAt: limitResetsAt) }
        if status == 429 { return .limitReached(resetsAt: nil) }
        if let status, status >= 500 { return .busy }
        return .unexpected(text)
    }

    // MARK: - What Claude Code is given

    static func arguments(
        _ configuration: Configuration, conversation: UUID, resume: Bool
    ) -> [String] {
        [
            "-p",
            "--input-format", "stream-json",
            "--output-format", "stream-json",
            "--verbose", "--include-partial-messages",
            "--model", configuration.model,
            "--effort", configuration.effort,
            "--system-prompt", configuration.instructions,
            // Answers only: no tools, connected services or personal customizations.
            "--tools", "",
            "--strict-mcp-config",
            "--safe-mode",
            "--disable-slash-commands",
            // Without this, "@" and a file name in a question would still read that file.
            "--settings", #"{"permissions":{"deny":["Read"]}}"#,
            resume ? "--resume" : "--session-id", SavedConversations.name(conversation),
        ]
    }

    /// Removes API keys and other settings that could switch away from the plan.
    static func cleaned(_ environment: [String: String]) -> [String: String] {
        environment.filter { name, _ in
            name == "CLAUDE_CONFIG_DIR"
                || !(name.hasPrefix("ANTHROPIC_") || name.hasPrefix("CLAUDE"))
        }
    }

    static func message(_ text: String) throws -> Data {
        struct Message: Encodable {
            struct Content: Encodable {
                let role = "user"
                let content: String
            }
            let type = "user"
            let message: Content
        }
        // A question starting with "/" would be treated as a command without the space.
        let content = text.hasPrefix("/") ? " " + text : text
        return try JSONEncoder().encode(Message(message: .init(content: content)))
    }

    static let interrupt = Data(
        #"{"type":"control_request","request_id":"stop","request":{"subtype":"interrupt"}}"#.utf8)
}
