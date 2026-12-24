import PromptBox
import SwiftUI

/// The same as writing @State, which in newer SDKs only builds with the full Xcode app.
typealias Stored = SwiftUI.State

/// Colors and font of the menu. The accent is the user's own.
struct Theme {
    let ink = Color(red: 0.96, green: 0.94, blue: 0.93)
    let paper = Color(red: 0.11, green: 0.1, blue: 0.12)
    let raised = Color(red: 0.2, green: 0.18, blue: 0.21)
    let accent: Color
    let onAccent: Color

    var faded: Color { ink.opacity(0.6) }

    init(accent hex: String) {
        let accent = NSColor(hex: hex) ?? .systemPink
        self.accent = Color(nsColor: accent)
        onAccent = accent.isBright ? paper : .white
    }

    /// At this size every pixel of the font covers whole pixels of a Retina screen.
    static var font: Font {
        NSFont(name: "m5x7", size: 24) == nil
        ? Font.system(size: 13, design: .monospaced) : Font.custom("m5x7", fixedSize: 24)
    }
}

extension EnvironmentValues {
    private struct Key: EnvironmentKey {
        static let defaultValue = Theme(accent: "#FFB5BF")
    }
    var theme: Theme {
        get { self[Key.self] }
        set { self[Key.self] = newValue }
    }
}

/// A rectangle with stepped corners, like a box in an old game.
struct PixelBox: Shape {
    var step = 3.0

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.addRect(rect.insetBy(dx: step * 2, dy: 0))
        path.addRect(rect.insetBy(dx: step, dy: step))
        path.addRect(rect.insetBy(dx: 0, dy: step * 2))
        return path
    }
}
