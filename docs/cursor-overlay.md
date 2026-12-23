# Cursor overlay component

**Purpose:** a small, self-contained component of Gilbert that draws something on screen that follows the cursor as it moves. The rest of the project should be able to turn it on, configure it and otherwise ignore it.

**Recommendation:** build a transparent, click-through overlay window in Swift/AppKit. Draw one Core Animation dot that chases the cursor with a spring. Keep the visual separate from the movement, so the dot can be replaced without touching the rest.

## What could follow the cursor?

| Idea | What it looks like | What it needs | Effort |
|---|---|---|---|
| **Spring dot** | A soft circle that lags, overshoots and settles | Overlay windows, frame timing, easing | Low |
| **Squash and stretch blob** | The dot, stretched along its direction of travel | Velocity, transforms | Low |
| **Ribbon trail** | A tapered line that fades out behind the cursor | Point history, path smoothing | Medium |
| **Chain** | Linked segments, like a tail or snake | Simple constraint physics | Medium |
| **Creature** | A character that walks over, then idles or sleeps when the cursor stops | Sprites, state machines | Medium |
| **Eyes** | Fixed in one spot, but always looking at the cursor | Angles, clamping | Low |
| **Particles** | Sparks or smoke emitted by movement | `CAEmitterLayer` or Metal | Medium |
| **Metaballs / glow** | Gooey blobs that merge and split | Metal fragment shaders | High |

The first two make a good starting point. The creature is the richest long-term direction: it reuses the same movement code and adds personality.

## How it fits into Gilbert

The component owns its overlay window, frame loop, movement and drawing. The host app owns everything app-wide: launch, the menu bar item, settings and quitting.

A small interface is enough to start:

```swift
@MainActor
public final class CursorOverlay {
    public struct Configuration {
        public var size: Double = 24
        public var stiffness: Double = 200
        public var damping: Double = 20
    }

    public var configuration: Configuration
    public init(configuration: Configuration = .init())

    public func start()
    public func stop()
}
```

- `stop()` closes the overlay and ends all frame callbacks and event monitors, so the component costs nothing when off.
- The component doesn't read or save settings itself. The host passes them in.
- Inside, movement and drawing are separate types, so movement can be tested without a window.

## Where does it draw?

- **Over the whole desktop (recommended).** A transparent window sits above other apps and lets clicks through. This is the most satisfying version and takes only a little extra setup.
- **Inside a normal window.** Easier to debug, but the effect stops at the window's edge.

## How to draw it

| Option | Good for | Drawback |
|---|---|---|
| **Core Animation (`CALayer`)** | Dots, blobs, sprites, simple trails | No custom per-pixel effects on macOS |
| **SwiftUI `Canvas`** | Quick 2D sketches | Still needs an AppKit window for the overlay |
| **SpriteKit** | Creatures, particles, physics | More framework than a dot needs |
| **Metal** | Metaballs, glow, thousands of particles | Much more setup |

Start with Core Animation. Move to Metal only when an idea needs it.

## How it works

Each display frame:

1. Read the cursor position.
2. Advance the dot toward it.
3. Move the dot's layer.

### Overlay window

A borderless `NSWindow` with:

- `isOpaque = false`, `backgroundColor = .clear`, `hasShadow = false`
- `ignoresMouseEvents = true`, so clicks reach the apps underneath
- `level = .statusBar`, or higher if it needs to cover more
- `collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]`

The Dock icon, menu bar item and Quit command belong to the host app, not this component.

### Cursor position

Read `NSEvent.mouseLocation` once per frame. It works while other apps are focused and needs no Accessibility permission. An event tap would be overkill here.

### Frame timing

Use `NSView.displayLink(target:selector:)` (macOS 14+), which follows the refresh rate of the view's display. Avoid a plain `Timer`, which isn't synchronized to the display.

### Movement

- **Exponential smoothing:** glides in with no overshoot.
  `position += (target - position) * (1 - exp(-speed * dt))`
- **Spring (recommended):** has weight and bounce.

```swift
let acceleration = (target - position) * stiffness - velocity * damping
velocity += acceleration * dt
position += velocity * dt
```

This is pseudocode: `CGPoint` has no built-in vector math, so use `SIMD2<Double>`.

Starting values: `stiffness = 200`, `damping = 20`. Lower damping gives more wobble; about 28 removes the overshoot. Clamp `dt` to roughly 1/30 s so a stall doesn't fling the dot across the screen.

## Things to watch for

- **It will always trail slightly.** The system draws the real cursor separately, so an overlay can't stick to it perfectly. Make the lag part of the design rather than trying to replace the cursor.
- **Implicit animations.** Layers you create yourself animate position changes by default, which fights the spring. Wrap updates in a `CATransaction` with actions disabled.
- **Coordinates.** `NSEvent.mouseLocation` uses global coordinates with a bottom-left origin. Convert them to the window's coordinates before drawing. Core Graphics events use a top-left origin.
- **Multiple displays.** Use one overlay window per screen and share the dot's state in global coordinates.
- **Battery.** Pause the display link once the dot settles, and resume when the mouse moves (a global `.mouseMoved` monitor can do this).
- **Accessibility.** Tone down or disable the effect when Reduce Motion is on.

## Build setup

This Mac runs macOS 27.3 on an M6 with Swift 6.4 and the Command Line Tools, but `xcodebuild` isn't available with the current setup.

- Make the component a **library target in a Swift Package**, so the rest of Gilbert can import it.
- Add a small **demo executable** that starts the component and provides a Quit menu item. Run it with `swift run` to develop the component on its own.
- Full Xcode becomes useful for SwiftUI previews, Metal debugging, and packaging a signed app.
- If we try Metal before installing Xcode, shaders can be compiled at runtime with `makeLibrary(source:options:)`.

## Implementation steps

1. **Overlay:** set up the library and demo targets, then show a static dot above other apps with clicks passing through.
2. **Follow:** pin the dot to the cursor to check coordinates and timing.
3. **Movement:** add the spring and tune it.
4. **Integration:** finalize the interface, add idle pausing, multiple displays and Reduce Motion, then connect it to the host app.
5. **Visuals:** add squash and stretch, then a trail or creature if the project calls for it.

The component is ready to use after step 4: the dot follows smoothly over other apps, never blocks a click, and starts and stops cleanly from the host app.

## Open questions

- What does the rest of Gilbert do, and what should make the overlay appear or disappear?
- Should the visual be an abstract effect or a character?
- Does the host need anything back from the component, such as cursor position or idle state?
- Should it follow constantly, or react to clicks, speed and idling too?
