import AppKit

/// Settings for the textbox and the shortcut that opens it.
///
/// To change something: edit a value, save, then quit and run
/// `swift run CursorOverlayDemo` again. Sizes and distances are in points;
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

    static let textColorInDarkMode = NSColor.white
    static let textColorInLightMode = NSColor(white: 0.1, alpha: 1)
    /// Strength of the soft glow that keeps text readable, from 0 (off) to 1.
    static let glowStrength = 0.6

    // MARK: - Keyboard shortcut

    /// One letter or number, pressed together with the keys below.
    static let shortcutKey: Character = "g"
    /// Any of .control, .option, .command and .shift.
    static let shortcutModifiers: NSEvent.ModifierFlags = [.control, .option]
}
