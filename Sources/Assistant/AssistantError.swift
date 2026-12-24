import Foundation

/// What went wrong. The app shows this in the menu bar menu, and its own
/// default message in the textbox.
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
            "We've hit your plan's limit. It resets \(date.shortDescription)."
        case .limitReached(nil): "We've hit your plan's limit. Try again later."
        case .offline: "I can't reach the internet."
        case .busy: "Claude is busy. Try again shortly."
        case .noAnswer: "I didn't get an answer. Try asking another way."
        case .unexpected(let detail): "Something went wrong. \(detail)"
        }
    }
}
