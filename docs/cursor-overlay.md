# The cat: how it works

`CursorOverlay` draws an image that trails the cursor, above other apps and on every screen. The app starts it, sets it up and otherwise ignores it.

To change how it looks or moves, use `/settings` or [`ImageSettings.swift`](../Sources/Gilbert/Config/ImageSettings.swift). No code changes are needed.

## Each frame

1. Read the cursor position.
2. Move the spring toward where the image should rest, below and to the right of the cursor.
3. Move the image there on every screen.
4. Report the position through `onMove`, so the textbox can move along with it.

Once the image is at rest, the frames stop until the mouse moves again, to save battery. `staysAwake` keeps them coming while the textbox is following the cursor.

## Choices worth knowing

- **Core Animation, not SwiftUI or Metal.** One moving image needs nothing more.
- **One see-through window per screen.** Each covers its whole screen and lets every click through.
- **Reading the cursor needs no permission.** It uses `NSEvent.mouseLocation`.
- **It always trails a little.** macOS draws the real cursor separately, so an overlay can't stick to it exactly. The spring makes that look deliberate.
- **Long pauses are capped** at 1/30 of a second, so a stall doesn't fling the image across the screen.
- **Pixel art** is only drawn at sizes where each of its pixels covers whole screen pixels, so none look uneven. It also moves in whole screen pixels, so it doesn't shimmer.
- **Reduce Motion:** when this is on in macOS, the image stays with the cursor instead of trailing it.
- **No image:** if the file can't be read, a plain dot appears instead.

## Movement

```swift
let acceleration = (target - position) * stiffness - velocity * damping
```

`stiffness` is **Speed** in the settings: higher catches up faster. `damping` is **Steadiness**: lower is bouncier, and at the usual speed about 28 has no bounce.

## Files

| File in `Sources/CursorOverlay` | What it does |
|---|---|
| `CursorOverlay.swift` | Windows and the frame loop |
| `Configuration.swift` | Image, size, distance and movement |
| `Drawing/DotView.swift` | Draws the image or the dot. Start here to add poses |
| `Drawing/Artwork.swift` | Finds the visible part of the image, so the text lines up with it |
| `Drawing/OverlayWindow.swift` | The see-through window |
| `Movement/Spring.swift` | The movement, with no drawing code, so it can be tested alone |
