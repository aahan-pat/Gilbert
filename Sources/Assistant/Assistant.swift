/// Anything that can answer questions. The textbox doesn't know which one is in use.
public protocol Assistant: Sendable {
    /// Sends a question and returns the answer piece by piece.
    func ask(_ question: String) async -> AsyncThrowingStream<String, Error>
    /// Stops the current answer. The conversation continues.
    func stop() async
    /// Forgets the conversation.
    func reset() async
}
