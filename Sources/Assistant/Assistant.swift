/// Anything that can answer questions. The textbox doesn't know which one is in use.
///
/// Wait for one call to finish before making the next.
public protocol Assistant: Sendable {
    /// Gets ready to answer, so the first question doesn't have to wait.
    func prepare() async
    /// Sends a question and returns the answer piece by piece.
    func ask(_ question: String) async -> AsyncThrowingStream<String, Error>
    /// Stops the current answer. The conversation continues.
    func stop() async
    /// Forgets the conversation. Also call this before quitting.
    func reset() async
}
