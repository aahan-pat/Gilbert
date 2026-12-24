import Foundation

/// One line of Claude Code's output, reduced to what Gilbert needs.
enum ClaudeCodeEvent: Equatable {
    /// The next piece of the answer.
    case text(String)
    /// Where the credentials come from. "none" means a normal sign-in, not an API key.
    case started(apiKeySource: String?)
    /// The request failed and is being tried again. No status means no reply at all.
    case retrying(attempt: Int, status: Int?)
    case limit(isReached: Bool, resetsAt: Date?)
    case finished(text: String?, isError: Bool, status: Int?)

    /// Returns nil for lines that don't matter, including kinds added in the future.
    init?(line: Data) {
        guard let line = try? JSONDecoder().decode(Line.self, from: line) else { return nil }
        switch (line.type, line.subtype) {
        case ("stream_event", _):
            guard line.event?.delta?.type == "text_delta", let text = line.event?.delta?.text
            else { return nil }
            self = .text(text)
        case ("system", "init"):
            self = .started(apiKeySource: line.apiKeySource)
        case ("system", "api_retry"):
            self = .retrying(attempt: line.attempt ?? 1, status: line.error_status)
        case ("rate_limit_event", _):
            self = .limit(
                isReached: line.rate_limit_info?.status == "rejected",
                resetsAt: line.rate_limit_info?.resetsAt.map(Date.init(timeIntervalSince1970:)))
        case ("result", _):
            // The subtype can say "success" for a failure, so only is_error counts.
            self = .finished(
                text: line.result ?? line.errors?.first, isError: line.is_error ?? false,
                status: line.api_error_status)
        default:
            return nil
        }
    }

    /// Names match Claude Code's output.
    private struct Line: Decodable {
        struct Event: Decodable { var delta: Delta? }
        struct Delta: Decodable {
            var type: String?
            var text: String?
        }
        struct Limit: Decodable {
            var status: String?
            var resetsAt: Double?
        }
        var type: String
        var subtype: String?
        var event: Event?
        var apiKeySource: String?
        var attempt: Int?
        var error_status: Int?
        var rate_limit_info: Limit?
        var result: String?
        var errors: [String]?
        var is_error: Bool?
        var api_error_status: Int?
    }
}
