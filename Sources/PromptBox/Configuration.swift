import AppKit

extension PromptBox {
    /// How the typed text looks and how much room it gets.
    public struct Configuration {
        /// The font's PostScript name. It must be installed on this Mac or loaded with
        /// `PromptBox.loadFonts(from:)`. Nil uses a standard monospaced font.
        public var fontName: String?
        public var fontSize = 16.0
        /// Distance from one line to the next, in points.
        public var lineHeight = 20.0
        /// How wide a line can get before it wraps, in points.
        public var textWidth = 300.0
        /// How many lines are shown before the text starts to scroll.
        public var maxLines = 8
        public var textColor = NSColor.white
        /// Used for the answer marker, the waiting animation and notes.
        public var accentColor = NSColor.systemPink
        /// Used for commands such as /new while they're being typed.
        public var commandColor = NSColor.systemBlue
        /// Used when a usage limit is close.
        public var warningColor = NSColor.systemOrange
        /// The keys that control the textbox while it has the keyboard.
        public var keys = Keys()
        /// How visible sent questions and hints are, from 0 (hidden) to 1 (like answers).
        public var dimmedOpacity = 0.55
        /// Shown in front of questions and the line being typed.
        public var questionMarker = ">"
        /// Shown in front of answers.
        public var answerMarker = "*"
        /// Shown in front of a line about something sent along with the question.
        public var attachmentMarker = "+"
        /// The waiting animation, one step after another.
        public var waitingMarkers = ["·", "+", "*", "+"]
        /// One of these is shown while waiting for an answer.
        public var waitingWords = ["Thinking"]
        /// Strength of the soft glow around the text, from 0 to 1.
        public var glowStrength = 0.6

        public init() {}
    }

    /// A key that isn't set can't be used. Typing /new, /exit and /settings always works.
    public struct Keys {
        public var send = Shortcut("return")
        /// Stops an answer, or closes the textbox.
        public var close = Shortcut("escape")
        public var newConversation: Shortcut?
        public var settings: Shortcut?

        public init() {}
    }
}
