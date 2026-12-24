/// Types out practice answers, for building the interface without using Claude.
public actor FakeAssistant: Assistant {
    private let thinkingTime: Duration
    private let wordTime: Duration
    private var current: Task<Void, Never>?
    private var questionsAsked = 0

    public init(thinkingTime: Duration = .seconds(1.5), wordTime: Duration = .milliseconds(45)) {
        self.thinkingTime = thinkingTime
        self.wordTime = wordTime
    }

    public func ask(_ question: String) -> AsyncThrowingStream<String, Error> {
        current?.cancel()
        let answer = Self.answer(to: question, number: questionsAsked)
        questionsAsked += 1

        let (stream, continuation) = AsyncThrowingStream<String, Error>.makeStream()
        let task = Task { [thinkingTime, wordTime] in
            do {
                try await Task.sleep(for: thinkingTime)
                for piece in Self.pieces(of: answer) {
                    continuation.yield(piece)
                    try await Task.sleep(for: wordTime)
                }
            } catch {}  // Stopped partway.
            continuation.finish()
        }
        continuation.onTermination = { _ in task.cancel() }
        current = task
        return stream
    }

    public func stop() {
        current?.cancel()
        current = nil
    }

    public func reset() {
        stop()
        questionsAsked = 0
    }

    /// Words with the spaces that follow them, so joining them gives back the answer.
    static func pieces(of answer: String) -> [String] {
        var pieces: [String] = []
        var piece = ""
        for character in answer {
            if !character.isWhitespace, piece.last?.isWhitespace == true {
                pieces.append(piece)
                piece = ""
            }
            piece.append(character)
        }
        return piece.isEmpty ? pieces : pieces + [piece]
    }

    static func answer(to question: String, number: Int) -> String {
        question.lowercased().contains("long") ? longAnswer : answers[number % answers.count]
    }

    static let answers = [
        "This is a practice answer. I'm not connected to Claude yet, but this is how I'll talk.",
        "Still pretending! Ask for something \"long\" and I'll give you enough text to scroll.",
        "Three things to try:\n- press Escape while I talk\n- copy this with Cmd+C\n- ask me again",
    ]

    static let longAnswer = """
        Here's a long practice answer, so you can try scrolling.

        Cats sleep for around twelve to sixteen hours a day. Most of that is light sleep, \
        with their ears still turning toward small sounds.

        They're most active at dawn and dusk, which suits hunting small animals. It also \
        explains why yours might want breakfast at five in the morning.

        When a cat blinks slowly at you, it’s usually a sign of trust — try blinking \
        slowly back.

        That's the end. Scroll up to read it again, or type below to ask something else.
        """
}
