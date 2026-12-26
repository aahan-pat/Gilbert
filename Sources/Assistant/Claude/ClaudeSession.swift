import Foundation

/// One of the user's Claude Code sessions on this Mac.
public struct ClaudeSession: Equatable, Sendable {
    /// In the order they're listed: the ones that need the user come first.
    public enum State: Int, Sendable {
        case waiting, working, failed, done, idle, stopped

        var description: String {
            switch self {
            case .waiting: "NEEDS YOU"
            case .working: "WORKING"
            case .failed: "FAILED"
            case .done: "DONE"
            case .idle: "IDLE"
            case .stopped: "STOPPED"
            }
        }
    }

    public var name: String
    /// Where it's working.
    public var folder: URL
    public var state: State

    /// Reads the output of `claude agents --json`.
    static func list(from data: Data) throws -> [ClaudeSession] {
        try JSONDecoder().decode([Entry].self, from: data).map(\.session)
    }

    /// Two lines per session: "WORKING  Fix the icon", then "  in Gilbert".
    public static func summary(of sessions: [ClaudeSession], limit: Int = 10) -> String {
        guard !sessions.isEmpty else { return "No Claude Code sessions are open." }
        let sorted = sessions.sorted {
            ($0.state.rawValue, $0.name) < ($1.state.rawValue, $1.name)
        }
        var lines = sorted.prefix(limit).map {
            "\($0.state.description)  \($0.name)\n  in \($0.folder.lastPathComponent)"
        }
        if sorted.count > limit { lines.append("and \(sorted.count - limit) more") }
        return lines.joined(separator: "\n")
    }

    /// Names match Claude Code's output.
    private struct Entry: Decodable {
        var name: String?
        var cwd: String
        /// Only for sessions in the background.
        var state: String?
        /// Only while its process is running.
        var status: String?

        var session: ClaudeSession {
            let name = (name ?? "").split(whereSeparator: \.isWhitespace).joined(separator: " ")
            return ClaudeSession(
                name: name.isEmpty ? "Unnamed" : name, folder: URL(filePath: cwd),
                state: summary)
        }

        private var summary: State {
            switch (state, status) {
            case ("failed", _): .failed
            case ("stopped", _): .stopped
            case ("blocked", _), (_, "waiting"): .waiting
            case ("working", _), (_, "busy"): .working
            case ("done", _): .done
            default: .idle
            }
        }
    }
}
