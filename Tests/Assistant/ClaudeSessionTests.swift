import Foundation
import Testing

@testable import Assistant

@Test func readsSessionsAndPutsTheOnesThatNeedTheUserFirst() throws {
    let output = #"""
        [
          {"pid": 1, "cwd": "/Work/App", "kind": "interactive", "startedAt": 1, "name": "Tidy up", "status": "idle"},
          {"cwd": "/Work/App", "kind": "background", "startedAt": 1, "id": "a", "name": "Old", "state": "done"},
          {"pid": 2, "cwd": "/Work/Site", "kind": "background", "startedAt": 1, "name": "Tests", "state": "working", "status": "busy"},
          {"pid": 3, "cwd": "/Work/Site", "kind": "interactive", "startedAt": 1, "name": "Two\nlines", "status": "waiting", "waitingFor": "permission prompt"},
          {"cwd": "/Work/Site", "kind": "background", "startedAt": 1, "state": "something new"}
        ]
        """#
    let sessions = try ClaudeSession.list(from: Data(output.utf8))
    #expect(
        ClaudeSession.summary(of: sessions) == """
            NEEDS YOU  Two lines
              in Site
            WORKING  Tests
              in Site
            DONE  Old
              in App
            IDLE  Tidy up
              in App
            IDLE  Unnamed
              in Site
            """)
    #expect(ClaudeSession.summary(of: sessions, limit: 1).hasSuffix("in Site\nand 4 more"))
    #expect(ClaudeSession.summary(of: []) == "No Claude Code sessions are open.")
}
