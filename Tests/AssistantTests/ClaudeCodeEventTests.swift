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
        ) == .limit(isReached: true, resetsAt: Date(timeIntervalSince1970: 1_798_095_600)))
    #expect(
        event(#"{"type":"system","subtype":"api_retry","attempt":3,"error_status":null}"#)
            == .retrying(attempt: 3, status: nil))
    #expect(
        event(#"{"type":"result","subtype":"success","is_error":true,"result":"Not logged in"}"#)
            == .finished(text: "Not logged in", isError: true, status: nil))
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
