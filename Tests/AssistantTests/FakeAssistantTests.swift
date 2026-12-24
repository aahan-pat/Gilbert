import Testing

@testable import Assistant

@Test func piecesJoinBackIntoTheAnswer() {
    for answer in FakeAssistant.answers + [FakeAssistant.longAnswer] {
        #expect(FakeAssistant.pieces(of: answer).joined() == answer)
    }
}

@Test func streamsTheWholeAnswerInPieces() async throws {
    let assistant = FakeAssistant(thinkingTime: .zero, wordTime: .zero)
    var pieces: [String] = []
    for try await piece in await assistant.ask("hello") { pieces.append(piece) }
    #expect(pieces.count > 5)
    #expect(pieces.joined() == FakeAssistant.answers[0])
}

@Test func stopEndsTheAnswerEarly() async throws {
    let assistant = FakeAssistant(thinkingTime: .zero, wordTime: .milliseconds(20))
    var text = ""
    for try await piece in await assistant.ask("something long") {
        text += piece
        await assistant.stop()
    }
    #expect(!text.isEmpty && text.count < FakeAssistant.longAnswer.count / 2)
}
