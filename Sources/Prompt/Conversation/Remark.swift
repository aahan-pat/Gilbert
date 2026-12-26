extension PromptBox {
    /// A remark above the typing line that isn't part of the conversation. Hidden while an
    /// answer arrives.
    public struct Remark: Equatable {
        public enum Tone { case normal, faded, warning }
        public var text: String
        public var tone: Tone

        public init(_ text: String, tone: Tone = .faded) {
            self.text = text
            self.tone = tone
        }
    }
}
