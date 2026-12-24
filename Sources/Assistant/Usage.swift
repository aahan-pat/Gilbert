import Foundation

/// How much of the plan and of the conversation's room has been used, as last reported.
/// Anything that wasn't reported is nil.
public struct Usage: Equatable, Sendable {
    /// A limit that starts over at a certain time.
    public struct Limit: Equatable, Sendable {
        /// From 0 to 1.
        public var used: Double
        public var resetsAt: Date?
    }

    public var fiveHours: Limit?
    public var week: Limit?
    /// How long the conversation is, and how long it can get, in tokens.
    public var conversation: Int?
    public var conversationLimit: Int?

    public init() {}

    /// From here on a limit is worth pointing out.
    static let warningLevel = 0.8

    /// Leaves out limits that have started over since they were reported.
    private func current(_ limit: Limit?, at now: Date) -> Limit? {
        guard let limit, limit.resetsAt.map({ $0 > now }) ?? true else { return nil }
        return limit
    }

    public func isNearLimit(at now: Date = .now) -> Bool {
        [fiveHours, week].contains { (current($0, at: now)?.used ?? 0) >= Self.warningLevel }
    }

    /// Short enough for one line, such as "5h 9%  week 8%", or two when a limit is close.
    /// Nil if nothing is known.
    public func summary(at now: Date = .now) -> String? {
        let parts = [("5h", fiveHours), ("week", week)].compactMap { name, limit -> String? in
            guard let limit = current(limit, at: now) else { return nil }
            let text = "\(name) \(Self.percent(limit.used))"
            guard limit.used >= Self.warningLevel, let date = limit.resetsAt else { return text }
            return "\(text), resets \(date.shortDescription)"
        }
        return parts.isEmpty ? nil : parts.joined(separator: isNearLimit(at: now) ? "\n" : "  ")
    }

    /// Everything that's known, one item per line.
    public func details(at now: Date = .now) -> String {
        var lines = [("5 hours", fiveHours), ("Week", week)]
            .compactMap { name, limit -> String? in
                guard let limit = current(limit, at: now) else { return nil }
                let reset = limit.resetsAt.map { ", resets \($0.shortDescription)" } ?? ""
                return "\(name): \(Self.percent(limit.used))\(reset)"
            }
        if lines.isEmpty {
            lines.append("Shows up after Claude's next answer.")
        }
        if let conversation {
            let limit = conversationLimit.map { " of \($0.formatted())" } ?? ""
            lines.append("Chat: \(conversation.formatted())\(limit) tokens")
        }
        return lines.joined(separator: "\n")
    }

    private static func percent(_ value: Double) -> String {
        "\(Int((value * 100).rounded()))%"
    }
}

extension Date {
    /// Just the time if it's today, otherwise the day as well.
    var shortDescription: String {
        let time = formatted(date: .omitted, time: .shortened)
        guard !Calendar.current.isDateInToday(self) else { return "at \(time)" }
        return "\(formatted(.dateTime.weekday(.abbreviated))) at \(time)"
    }
}
