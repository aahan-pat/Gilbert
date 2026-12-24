import Foundation
import Testing

@testable import Assistant

private let now = Date.now

private func usage(_ fiveHours: Double, _ week: Double) -> Usage {
    var usage = Usage()
    usage.fiveHours = .init(used: fiveHours, resetsAt: now + 3600)
    usage.week = .init(used: week, resetsAt: now + 3 * 86400)
    return usage
}

@Test func summarizesUsage() throws {
    #expect(usage(0.09, 0.084).summary(at: now) == "5h 9%  week 8%")
    #expect(!usage(0.79, 0.5).isNearLimit(at: now))

    let near = usage(0.84, 0.1)
    #expect(near.isNearLimit(at: now))
    let line = try #require(near.summary(at: now))
    #expect(line.hasPrefix("5h 84%, resets ") && line.hasSuffix("\nweek 10%"))
}

@Test func leavesOutWhatIsNotKnownOrOutOfDate() {
    #expect(Usage().summary() == nil && !Usage().isNearLimit())
    #expect(Usage().details().contains("after Claude's next answer"))

    let later = now + 2 * 3600  // The 5-hour limit has started over.
    #expect(usage(0.95, 0.2).summary(at: later) == "week 20%")
    #expect(!usage(0.95, 0.2).isNearLimit(at: later))
}

@Test func detailsIncludeTheConversation() {
    var usage = usage(0.09, 0.08)
    usage.conversation = 622
    usage.conversationLimit = 1_000_000
    let lines = usage.details(at: now).split(separator: "\n")
    #expect(lines.count == 3)
    #expect(lines[0].hasPrefix("5 hours: 9%, resets "))
    #expect(lines[1].hasPrefix("Week: 8%, resets "))
    #expect(lines[2] == "Chat: 622 of \(1_000_000.formatted()) tokens")
}
