import Foundation
import Testing

@testable import Assistant

private func event(_ line: String) -> ClaudeCodeEvent? { ClaudeCodeEvent(line: Data(line.utf8)) }

/// The lines are shortened from real Claude Code output.
@Test func readsClaudeCodeOutput() {
    #expect(
        event(#"{"type":"system","subtype":"init","apiKeySource":"none","tools":[]}"#)
            == .started(apiKeySource: "none"))
    #expect(
        event(
            #"{"type":"stream_event","event":{"type":"content_block_delta","index":0,"delta":{"type":"text_delta","text":"ok é"}}}"#
        ) == .text("ok é"))
    #expect(
        event(
            #"{"type":"rate_limit_event","rate_limit_info":{"status":"rejected","resetsAt":1798095600}}"#
        ) == .limit(
            isReached: true, resetsAt: Date(timeIntervalSince1970: 1_798_095_600),
            fiveHours: nil, week: nil))
    #expect(
        event(
            #"{"type":"rate_limit_event","rate_limit_info":{"status":"allowed","unifiedWindows":{"five_hour":{"utilization":0.09,"resetsAt":1798144800},"seven_day":{"utilization":0.08}}}}"#
        ) == .limit(
            isReached: false, resetsAt: nil,
            fiveHours: .init(used: 0.09, resetsAt: Date(timeIntervalSince1970: 1_798_144_800)),
            week: .init(used: 0.08, resetsAt: nil)))
    #expect(
        event(
            #"{"type":"result","result":"Hi","usage":{"input_tokens":4,"cache_creation_input_tokens":12,"cache_read_input_tokens":610,"output_tokens":6},"modelUsage":{"claude-sonnet-5-6":{"contextWindow":1000000}}}"#
        ) == .finished(
            text: "Hi", isError: false, status: nil, size: 632, sizeLimit: 1_000_000))
    #expect(
        event(#"{"type":"system","subtype":"api_retry","attempt":3,"error_status":null}"#)
            == .retrying(attempt: 3, status: nil))
    #expect(
        event(#"{"type":"result","subtype":"success","is_error":true,"result":"Not logged in"}"#)
            == .finished(text: "Not logged in", isError: true, status: nil))
}

/// Usage is extra. If its format changes, answers must still arrive.
@Test func unexpectedUsageDoesNotHideTheAnswer() {
    #expect(
        event(#"{"type":"result","result":"Hi","usage":"new","modelUsage":[1]}"#)
            == .finished(text: "Hi", isError: false, status: nil))
    #expect(
        event(
            #"{"type":"rate_limit_event","rate_limit_info":{"status":"rejected","unifiedWindows":[1]}}"#
        ) == .limit(isReached: true, resetsAt: nil, fiveHours: nil, week: nil))
}

@Test func ignoresEverythingElse() {
    for line in [
        "", "not json", #"{"type":"something_new"}"#, #"{"type":"assistant","message":{}}"#,
        #"{"type":"stream_event","event":{"delta":{"type":"thinking_delta","thinking":"hm"}}}"#,
        #"{"type":"stream_event","event":{"type":"message_stop"}}"#,
    ] {
        #expect(event(line) == nil)
    }
}
