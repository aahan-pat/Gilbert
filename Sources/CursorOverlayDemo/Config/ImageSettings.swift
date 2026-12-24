/// Settings for the image that follows the cursor.
///
/// These are the starting values. Anything changed in the /settings menu is used instead.
/// To change one here: edit it, save, then quit and run `swift run CursorOverlayDemo` again. Sizes and distances are in points;
/// a Retina screen has 2 pixels per point.
@MainActor
enum ImageSettings {

    // MARK: - Image

    /// The image file, inside Resources/img/.
    static let imageFile = "cursor.png"
    /// Makes the image bigger or smaller: 2 is double, 0.5 is half.
    static let imageScale = 1.0
    /// Longest side of the image when the scale is 1.
    static let imageSize = 48.0
    /// true keeps pixel art crisp. Use false for photos and smooth artwork.
    static let isPixelArt = true
    /// How far right of and below the cursor the image sits. The text mirrors this.
    static let distanceRight = 14.0
    static let distanceBelow = 14.0

    // MARK: - Movement

    /// How quickly the cat chases the cursor. Lower lags further behind.
    static let chaseSpeed = 200.0
    /// How soon the wobble dies out. Lower is bouncier; about 28 has no bounce.
    static let wobbleControl = 20.0
}
