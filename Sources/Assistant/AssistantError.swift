import Foundation

/// What went wrong. The app prints this in Terminal and shows its own default message.
public enum AssistantError: LocalizedError, Equatable {
    case notInstalled
    case signedOut
    case usesAPIKey
    case limitReached(resetsAt: Date?)
    case offline
    case busy
    case noAnswer
    case unexpected(String)

    public var errorDescription: String? {
        switch self {
        case .notInstalled: "I can't find Claude Code on this Mac."
        case .signedOut: "I'm signed out. Open Terminal, run claude, then type /login."
        case .usesAPIKey:
            "Claude Code is using an API key, not your plan, so I stopped to avoid extra charges."
        case .limitReached(let date?):
            "We've hit your plan's limit. It resets \(Self.describe(date))."
        case .limitReached(nil): "We've hit your plan's limit. Try again later."
        case .offline: "I can't reach the internet."
        case .busy: "Claude is busy. Try again shortly."
        case .noAnswer: "I didn't get an answer. Try asking another way."
        case .unexpected(let detail): "Something went wrong. \(detail)"
        }
    }

    /// Just the time if it's today, otherwise the day as well.
    private static func describe(_ date: Date) -> String {
        let time = date.formatted(date: .omitted, time: .shortened)
        guard !Calendar.current.isDateInToday(date) else { return "at \(time)" }
        return "\(date.formatted(.dateTime.weekday(.wide))) at \(time)"
    }
}
