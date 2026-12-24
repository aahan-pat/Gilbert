import AppKit
import Testing

@testable import SelectedText

@Test func tidiesAndLimitsTheText() throws {
    #expect(Highlight(" \n\t\u{FFFC} ", limit: 100) == nil)
    let short = try #require(Highlight("\n  one\n two  ", limit: 100))
    #expect(short.text == "one\n two" && !short.isCut)
    let long = try #require(Highlight("abcdef", limit: 3))
    #expect(long.text == "abc" && long.isCut)
}

@Test func summariesFitOnOneLine() throws {
    func summary(_ text: String, limit: Int = 1000) throws -> String {
        try #require(Highlight(text, limit: limit)).summary
    }
    #expect(try summary("one\ntwo") == "\"one two\"")
    #expect(
        try summary("The mitochondria is the powerhouse")
            == "\"The mitochondria i...\" 5 words")
    #expect(try summary(String(repeating: "x", count: 50)).hasSuffix("...\" 1 word"))
    #expect(try summary("one two three", limit: 7) == "\"one two\" first 2 words")
}

@Test func messagesKeepTheQuestionSeparate() throws {
    let highlight = try #require(Highlight("some text", limit: 100))
    #expect(
        highlight.message(with: "explain") == """
            <highlighted_text>
            some text
            </highlighted_text>

            explain
            """)
    let cut = try #require(Highlight("some text", limit: 4))
    #expect(cut.message(with: "explain").contains("Only the start"))
}
