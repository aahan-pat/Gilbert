import Foundation

/// One line of Claude Code's output, reduced to what Gilbert needs.
enum ClaudeCodeEvent: Equatable {
    /// The next piece of the answer.
    case text(String)
    /// Where the credentials come from. "none" means a normal sign-in, not an API key.
    case started(apiKeySource: String?)
    /// The request failed and is being tried again. No status means no reply at all.
    case retrying(attempt: Int, status: Int?)
    case limit(isReached: Bool, resetsAt: Date?, fiveHours: Usage.Limit?, week: Usage.Limit?)
    /// The size is how long the conversation is now, and its limit, in tokens.
    case finished(
        text: String?, isError: Bool, status: Int?, size: Int? = nil, sizeLimit: Int? = nil)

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
                resetsAt: line.rate_limit_info?.resetsAt.map(Date.init(timeIntervalSince1970:)),
                fiveHours: line.rate_limit_info?.unifiedWindows?.value?.five_hour?.limit,
                week: line.rate_limit_info?.unifiedWindows?.value?.seven_day?.limit)
        case ("result", _):
            // The subtype can say "success" for a failure, so only is_error counts.
            self = .finished(
                text: line.result ?? line.errors?.first, isError: line.is_error ?? false,
                status: line.api_error_status, size: line.usage?.value?.total,
                sizeLimit: line.modelUsage?.value?.values.compactMap(\.contextWindow).max())
        default:
            return nil
        }
    }

    /// Becomes nil instead of failing the whole line when the contents aren't as expected.
    private struct Lenient<Value: Decodable>: Decodable {
        var value: Value?
        init(from decoder: Decoder) { value = try? Value(from: decoder) }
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
            var unifiedWindows: Lenient<Windows>?
        }
        struct Windows: Decodable {
            var five_hour: Window?
            var seven_day: Window?
        }
        struct Window: Decodable {
            var utilization: Double?
            var resetsAt: Double?

            var limit: Usage.Limit? {
                utilization.map {
                    Usage.Limit(
                        used: $0, resetsAt: resetsAt.map(Date.init(timeIntervalSince1970:)))
                }
            }
        }
        struct Tokens: Decodable {
            var input_tokens: Int?
            var cache_creation_input_tokens: Int?
            var cache_read_input_tokens: Int?
            var output_tokens: Int?

            /// Nil when nothing was counted, such as after an error.
            var total: Int? {
                let sum = [
                    input_tokens, cache_creation_input_tokens, cache_read_input_tokens,
                    output_tokens,
                ].compactMap { $0 }.reduce(0, +)
                return sum > 0 ? sum : nil
            }
        }
        struct Model: Decodable { var contextWindow: Int? }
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
        var usage: Lenient<Tokens>?
        var modelUsage: Lenient<[String: Model]>?
    }
}
