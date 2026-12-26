import Foundation
import Testing

@testable import Assistant

/// Stands in for Claude Code: notes how it was started, saves a conversation file, and
/// answers according to words in the question.
private let script = #"""
    #!/bin/sh
    if [ "$1" = agents ]; then
        echo "$*" > "$CLAUDE_CONFIG_DIR/listed"
        cat "$CLAUDE_CONFIG_DIR/sessions"
        exit
    fi
    echo "$*" >> "$CLAUDE_CONFIG_DIR/starts"
    env > "$CLAUDE_CONFIG_DIR/environment"
    for id; do :; done
    say() { printf '{"type":"stream_event","event":{"delta":{"type":"text_delta","text":"%s"}}}\n' "$1"; }
    while read -r line; do
        printf '%s\n' "$line" >> "$CLAUDE_CONFIG_DIR/received"
        mkdir -p "$CLAUDE_CONFIG_DIR/projects/gilbert"
        touch "$CLAUDE_CONFIG_DIR/projects/gilbert/$id.jsonl"
        echo '{"type":"system","subtype":"init","apiKeySource":"none"}'
        case "$line" in
            *interrupt*) echo '{"type":"result","is_error":true}' ;;
            *crash*) say "Half"; exit 1 ;;
            *hang*) say "Half"; exec sleep 30 ;;
            *slow*) say "Half" ;;
            *key*) echo '{"type":"system","subtype":"init","apiKeySource":"user"}' ;;
            *signedout*) echo '{"type":"result","subtype":"success","is_error":true,"result":"Not logged in · Please run /login"}' ;;
            *limit*) echo '{"type":"rate_limit_event","rate_limit_info":{"status":"rejected","resetsAt":1000}}'
                echo '{"type":"result","is_error":true,"api_error_status":429,"result":"Limit"}' ;;
            *offline*) echo '{"type":"system","subtype":"api_retry","attempt":3,"error_status":null}' ;;
            *) say "Hello "; say "there"
                echo '{"type":"rate_limit_event","rate_limit_info":{"status":"allowed","unifiedWindows":{"five_hour":{"utilization":0.5}}}}'
                echo '{"type":"result","is_error":false,"result":"Hello there","usage":{"input_tokens":7}}' ;;
        esac
    done
    """#

private struct Setup {
    let root = URL.temporaryDirectory.appending(path: "Gilbert \(UUID())")
    let assistant: ClaudeCode

    init(idleTime: Duration = .seconds(60)) throws {
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let program = root.appending(path: "claude")
        try Data(script.utf8).write(to: program)
        try FileManager.default.setAttributes(
            [.posixPermissions: 0o755], ofItemAtPath: program.path)
        var configuration = ClaudeCode.Configuration()
        configuration.locations = ["/nowhere/claude", program.path]
        configuration.idleTime = idleTime
        assistant = ClaudeCode(
            configuration: configuration, folder: root.appending(path: "Support"),
            environment: [
                "CLAUDE_CONFIG_DIR": root.path, "PATH": "/usr/bin:/bin",
                "ANTHROPIC_API_KEY": "test", "CLAUDE_CODE_USE_BEDROCK": "1",
            ])
    }

    func answer(_ question: String) async throws -> String {
        var text = ""
        for try await piece in await assistant.ask(question) { text += piece }
        return text
    }

    /// Asks, then stops after the first piece of the answer.
    func askAndStop(_ question: String) async throws {
        for try await _ in await assistant.ask(question) { await assistant.stop() }
    }

    func lines(_ file: String) -> [String] {
        let text = try? String(contentsOf: root.appending(path: file), encoding: .utf8)
        return text?.split(separator: "\n").map(String.init) ?? []
    }

    func files(_ folder: String) -> [String] {
        (try? FileManager.default.contentsOfDirectory(atPath: root.appending(path: folder).path))
            ?? []
    }

    func cleanUp() async {
        await assistant.reset()
        try? FileManager.default.removeItem(at: root)
    }
}

@Test func followUpsUseTheSameProcess() async throws {
    let setup = try Setup()
    await setup.assistant.prepare()
    #expect(try await setup.answer("one") == "Hello there")
    #expect(try await setup.answer("two") == "Hello there")
    #expect(setup.lines("starts").count == 1)
    #expect(setup.lines("starts")[0].contains("--session-id"))
    await setup.cleanUp()
}

@Test func resumesAfterBeingClosedForIdling() async throws {
    let setup = try Setup(idleTime: .milliseconds(50))
    _ = try await setup.answer("one")
    try await Task.sleep(for: .milliseconds(400))
    #expect(try await setup.answer("two") == "Hello there")
    let starts = setup.lines("starts")
    #expect(starts.count == 2)
    let id = try #require(starts.first?.split(separator: " ").last)
    #expect(starts.last?.hasSuffix("--resume \(id)") == true)
    await setup.cleanUp()
}

@Test func newSettingsApplyFromTheNextQuestionInTheSameConversation() async throws {
    let setup = try Setup()
    _ = try await setup.answer("one")
    var configuration = ClaudeCode.Configuration()
    configuration.locations = [setup.root.appending(path: "claude").path]
    configuration.model = "opus"
    await setup.assistant.configure(configuration)
    await setup.assistant.configure(configuration)
    #expect(setup.lines("starts").count == 1)
    #expect(try await setup.answer("two") == "Hello there")
    #expect(try await setup.answer("three") == "Hello there")
    let starts = setup.lines("starts")
    #expect(starts.count == 2)
    #expect(starts.last?.contains("--model opus") == true)
    #expect(starts.last?.contains("--resume") == true)
    await setup.cleanUp()
}

@Test func resumesAfterACrash() async throws {
    let setup = try Setup()
    await #expect(throws: AssistantError.unexpected("Claude Code ended early.")) {
        try await setup.answer("crash")
    }
    #expect(try await setup.answer("two") == "Hello there")
    #expect(setup.lines("starts").last?.contains("--resume") == true)
    await setup.cleanUp()
}

@Test func stoppingKeepsTheProcessOpen() async throws {
    let setup = try Setup()
    try await setup.askAndStop("slow")
    #expect(try await setup.answer("two") == "Hello there")
    #expect(setup.lines("starts").count == 1)
    await setup.cleanUp()
}

@Test func stoppingWorksEvenIfItDoesNotRespond() async throws {
    let setup = try Setup()
    try await setup.askAndStop("hang")
    #expect(try await setup.answer("two") == "Hello there")
    #expect(setup.lines("starts").count == 2)
    await setup.cleanUp()
}

@Test func resetDeletesTheConversationAndStartsANewOne() async throws {
    let setup = try Setup()
    _ = try await setup.answer("one")
    #expect(setup.files("projects/gilbert").count == 1)
    let unrelated = setup.root.appending(path: "projects/gilbert/\(UUID()).jsonl")
    try Data().write(to: unrelated)

    await setup.assistant.reset()
    #expect(setup.files("projects/gilbert") == [unrelated.lastPathComponent])
    #expect(setup.files("Support/Open Conversations").isEmpty)
    _ = try await setup.answer("two")
    #expect(setup.lines("starts").allSatisfy { $0.contains("--session-id") })
    #expect(Set(setup.lines("starts")).count == 2)
    await setup.cleanUp()
}

@Test func reportsUsageAfterAnAnswer() async throws {
    let setup = try Setup()
    #expect(await setup.assistant.usage == Usage())
    _ = try await setup.answer("one")
    #expect(await setup.assistant.usage.fiveHours?.used == 0.5)
    #expect(await setup.assistant.usage.conversation == 7)
    await setup.assistant.reset()  // The plan's limits outlast the conversation.
    #expect(await setup.assistant.usage.fiveHours?.used == 0.5)
    #expect(await setup.assistant.usage.conversation == nil)
    await setup.cleanUp()
}

@Test func cleansUpOnlyAfterCopiesThatAreGone() throws {
    let root = URL.temporaryDirectory.appending(path: "Gilbert \(UUID())")
    defer { try? FileManager.default.removeItem(at: root) }
    let saved = SavedConversations(
        notes: root.appending(path: "notes"), projects: root.appending(path: "projects"))
    let folder = root.appending(path: "projects/gilbert")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let (gone, open) = (UUID(), UUID())
    for id in [gone, open] {
        try saved.note(id)
        try Data().write(to: folder.appending(path: SavedConversations.name(id) + ".jsonl"))
    }
    let finished = try Process.run(URL(filePath: "/usr/bin/true"), arguments: [])
    finished.waitUntilExit()
    try Data("\(finished.processIdentifier)".utf8)
        .write(to: saved.notes.appending(path: SavedConversations.name(gone)))

    saved.deleteLeftovers()
    #expect(!saved.exists(gone))
    #expect(saved.exists(open))
}

@Test func explainsProblems() async throws {
    let setup = try Setup()
    let problems: [(String, AssistantError)] = [
        ("signedout", .signedOut), ("key", .usesAPIKey), ("offline", .offline),
        ("limit", .limitReached(resetsAt: Date(timeIntervalSince1970: 1000))),
    ]
    for (question, problem) in problems {
        await #expect(throws: problem) { try await setup.answer(question) }
    }
    #expect(try await setup.answer("fine again") == "Hello there")
    await setup.cleanUp()

    var configuration = ClaudeCode.Configuration()
    configuration.locations = ["/nowhere/claude"]
    let missing = ClaudeCode(configuration: configuration, folder: setup.root, environment: [:])
    await #expect(throws: AssistantError.notInstalled) {
        for try await _ in await missing.ask("hi") {}
    }
}

@Test func questionsArriveUnchangedAndWithoutAPIKeys() async throws {
    let setup = try Setup()
    let question = "It's \"$(whoami)\" `ls`;\nnew line \\ é"
    _ = try await setup.answer(question)
    let line = try #require(setup.lines("received").first)
    let json = try JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any]
    #expect((json?["message"] as? [String: Any])?["content"] as? String == question)
    let environment = setup.lines("environment").joined(separator: "\n")
    #expect(!environment.contains("ANTHROPIC_API_KEY"))
    #expect(!environment.contains("BEDROCK"))
    await setup.cleanUp()
}

@Test func commandsAndFileReadingAreOff() throws {
    let message = try String(decoding: ClaudeCode.message("/usage"), as: UTF8.self)
    #expect(!message.contains(#""content":"\/"#) && !message.contains(#""content":"/"#))
    let arguments = ClaudeCode.arguments(.init(), conversation: UUID(), resume: false)
    let tools = try #require(arguments.firstIndex(of: "--tools"))
    #expect(arguments[tools + 1] == "")
    #expect(arguments.contains(#"{"permissions":{"deny":["Read"]}}"#))
}

@Test func listsOtherSessionsWithoutItsOwn() async throws {
    let setup = try Setup()
    let own = setup.root.appending(path: "Support/Claude Code").path
    // No line break at the end, which must not lose anything.
    let list = #"[{"cwd":"\#(own)","name":"Gilbert"},{"cwd":"/Work","name":"Other","status":"busy"}]"#
    let file = setup.root.appending(path: "sessions")
    try Data(list.utf8).write(to: file)
    let sessions = try await setup.assistant.sessions()
    #expect(sessions.map(\.name) == ["Other"] && sessions.first?.state == .working)
    #expect(setup.lines("listed") == ["agents --json --all"])
    #expect(setup.lines("starts").isEmpty)

    try Data("unknown option".utf8).write(to: file)
    await #expect(throws: AssistantError.self) { try await setup.assistant.sessions() }
    await setup.cleanUp()
}
