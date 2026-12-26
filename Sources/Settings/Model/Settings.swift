/// Everything that can be changed in the settings menu. The app fills in the defaults.
public struct Settings: Codable, Equatable, Sendable {
    // Cat
    public var showsImage = true
    public var imageScale = 1.0
    public var isPixelArt = true
    public var distanceRight = 14.0
    public var distanceBelow = 14.0
    public var chaseSpeed = 200.0
    public var steadiness = 20.0

    // Text
    /// A PostScript name. Empty means a standard font.
    public var font = ""
    public var fontSize = 16.0
    public var lineHeight = 20.0
    public var textWidth = 300.0
    public var maxLines = 8
    public var followsCursor = true

    // Color, written like "#FFB5BF"
    public var textColor = "#FFFFFF"
    public var accentColor = "#FFB5BF"
    public var commandColor = "#5CB3FF"
    public var dimmedOpacity = 0.55
    public var glowStrength = 0.6

    // Chat
    public var showsUsage = true
    public var usesHighlightedText = true
    public var highlightLimit = 8000
    public var questionMarker = ">"
    public var answerMarker = "*"
    public var highlightMarker = "+"
    /// Separated by commas.
    public var waitingWords = "Thinking"
    public var errorMessage = ""

    // Keys, written like "option+tab"
    /// Opens and hides the textbox from any app.
    public var shortcut = "option+tab"
    /// Shows and hides the cat from any app.
    public var catKey = "option+`"
    public var sendKey = "return"
    public var closeKey = "escape"
    public var newKey = "command+n"
    public var settingsKey = "command+,"

    // Claude
    public var model = "sonnet"
    public var effort = "low"
    public var quietMinutes = 10
    public var instructions = ""
    /// Lets /agents list the user's other Claude Code sessions.
    public var seesSessions = false

    public init() {}

    enum Page: String, CaseIterable {
        case cat = "Cat", text = "Text", color = "Color", chat = "Chat", keys = "Keys"
        case claude = "Claude"
    }

    /// Puts one page back to its defaults and leaves the others alone.
    mutating func reset(_ page: Page, to defaults: Settings) {
        var new = defaults
        for other in Page.allCases where other != page { new.copy(other, from: self) }
        self = new
    }

    private mutating func copy(_ page: Page, from other: Settings) {
        func copy<Value>(_ paths: WritableKeyPath<Settings, Value>...) {
            for path in paths { self[keyPath: path] = other[keyPath: path] }
        }
        switch page {
        case .cat:
            copy(\.showsImage, \.isPixelArt)
            copy(\.imageScale, \.distanceRight, \.distanceBelow, \.chaseSpeed, \.steadiness)
        case .text:
            copy(\.font)
            copy(\.fontSize, \.lineHeight, \.textWidth)
            copy(\.maxLines)
            copy(\.followsCursor)
        case .color:
            copy(\.textColor, \.accentColor, \.commandColor)
            copy(\.dimmedOpacity, \.glowStrength)
        case .chat:
            copy(\.questionMarker, \.answerMarker, \.highlightMarker)
            copy(\.waitingWords, \.errorMessage)
            copy(\.showsUsage, \.usesHighlightedText)
            copy(\.highlightLimit)
        case .keys:
            copy(\.shortcut, \.catKey, \.sendKey, \.closeKey, \.newKey, \.settingsKey)
        case .claude:
            copy(\.model, \.effort, \.instructions)
            copy(\.quietMinutes)
            copy(\.seesSessions)
        }
    }
}
