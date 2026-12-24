import AppKit

/// Settings for the textbox and the shortcut that opens it.
///
/// These are the starting values. Anything changed in the /settings menu is used instead.
/// To change one here: edit it, save, then quit and run `swift run CursorOverlayDemo` again. Sizes and distances are in points;
/// a Retina screen has 2 pixels per point.
@MainActor
enum TextSettings {

    // MARK: - Font and layout

    /// The font to use. To add another, put its .ttf or .otf file in Resources/font/
    /// and use its PostScript name, which Font Book shows. Included fonts, with a good
    /// size and line height for each:
    ///
    ///     "m5x7"                  32  26
    ///     "Tiny5-Regular"         16  20
    ///     "DotGothic16-Regular"   16  22
    static let fontName = "m5x7"
    /// Pixel fonts blur or look uneven at in-between sizes. At the sizes above, the
    /// pixels of m5x7 and Tiny5 are as big as the cat's.
    static let fontSize = 25.0
    /// Distance from one line to the next.
    static let lineHeight = 26.0
    /// How wide a line can get before it wraps.
    static let textWidth = 300.0
    /// How many lines are shown before the text starts to scroll.
    static let maxLines = 8

    /// true makes the text move with the cursor, like the image. false leaves it where
    /// it opened.
    static let followsCursor = true

    // MARK: - Colors

    /// Red, green and blue go from 0 to 1.
    static let textColor = NSColor.white
    /// Used for the answer marker, the waiting animation, notes such as "Stopped" and the
    /// settings menu. This pink matches the cat's nose.
    static let accentColor = NSColor(red: 1, green: 0.71, blue: 0.75, alpha: 1)
    /// Used for commands such as /new and /settings while you type them.
    static let commandColor = NSColor(red: 0.36, green: 0.7, blue: 1, alpha: 1)
    /// Used when you've almost reached one of your plan's limits.
    static let warningColor = NSColor(red: 1, green: 0.6, blue: 0.3, alpha: 1)
    /// How visible sent questions and hints are, from 0 (hidden) to 1 (like answers).
    static let dimmedOpacity = 0.55
    /// Strength of the soft glow that keeps text readable, from 0 (off) to 1.
    static let glowStrength = 0.6

    // MARK: - Conversation

    /// The symbols in front of questions and answers. A pixel font only has some
    /// symbols; others appear in a standard font.
    static let questionMarker = ">"
    static let answerMarker = "*"
    /// In front of the line showing which highlighted text goes with a question.
    static let highlightMarker = "+"
    /// The waiting animation, one step after another.
    static let waitingMarkers = ["·", "+", "*", "+"]
    /// One of these is picked for each question. Keep them short so the line fits.
    static let waitingWords = ["Thinking", "Pondering", "Purring", "Stretching", "Pawing"]

    // MARK: - Keys

    /// Opens and hides the textbox from any app. Write keys like "option+tab": any of
    /// control, option, command and shift, then a letter, a number, a symbol, or one of
    /// return, tab, space, escape and delete. This key and the next need control, option or
    /// command.
    static let shortcut = "option+tab"
    /// Shows and hides the cat from any app.
    static let catKey = "option+`"

    /// These work while the textbox has the keyboard. Return, tab and escape can be used on
    /// their own.
    static let sendKey = "return"
    /// Stops an answer, or closes the textbox.
    static let closeKey = "escape"
    static let newKey = "command+n"
    static let settingsKey = "command+,"
}
