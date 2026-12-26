import AppKit
import Carbon.HIToolbox

/// A key pressed together with others, written like "option+tab".
public struct Shortcut: Equatable, Sendable {
    let key: String
    public let modifiers: NSEvent.ModifierFlags

    /// Understands control, option, command and shift, plus a letter, a number, a symbol
    /// such as , or `, or one of return, tab, space, escape and delete. Anything that types
    /// something needs at least one of Control, Option or Command, so ordinary typing is
    /// never captured. Returns nil for anything else.
    public init?(_ text: String) {
        let parts = text.lowercased().split(separator: "+", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: .whitespaces) }
        guard let key = parts.last, Self.keyCodes[key] != nil else { return nil }
        var modifiers: NSEvent.ModifierFlags = []
        for name in parts.dropLast() {
            guard let modifier = Self.modifiers.first(where: { $0.names.contains(name) }) else {
                return nil
            }
            modifiers.insert(modifier.flag)
        }
        guard !modifiers.isDisjoint(with: Self.needed) || Self.typesNothing.contains(key)
        else { return nil }
        self.key = key
        self.modifiers = modifiers
    }

    /// The shortcut being pressed, or nil if it isn't one that can be used.
    @MainActor public init?(_ event: NSEvent) {
        guard let key = Self.keyCodes.first(where: { $0.value == Int(event.keyCode) })?.key
        else { return nil }
        let held = Self.modifiers.filter { event.modifierFlags.contains($0.flag) }
        self.init((held.map { $0.names[0] } + [key]).joined(separator: "+"))
    }

    private static let needed: NSEvent.ModifierFlags = [.control, .option, .command]
    private static let typesNothing: Set = ["return", "tab", "escape"]

    /// Whether this can be used while another app has the keyboard. Return on its own, for
    /// example, would stop working everywhere else.
    public var worksEverywhere: Bool { !modifiers.isDisjoint(with: Self.needed) }

    /// Whether this is needed for copying, pasting and other editing.
    public var isForEditing: Bool {
        ["command+x", "command+c", "command+v", "command+a", "command+z", "shift+command+z"]
            .contains(text)
    }

    /// As written in the settings, such as "option+tab".
    public var text: String {
        let held = Self.modifiers.filter { modifiers.contains($0.flag) }.map { $0.names[0] }
        return (held + [key]).joined(separator: "+")
    }

    /// In words, such as "Option + Tab".
    public var name: String {
        text.split(separator: "+").map(\.capitalized).joined(separator: " + ")
    }

    /// For showing the shortcut in a menu.
    public var menuKey: String {
        switch key {
        case "tab": "\t"
        case "space": " "
        case "escape": "\u{1B}"
        case "return": "\r"
        case "delete": "\u{8}"
        default: key
        }
    }

    var keyCode: UInt32 { UInt32(Self.keyCodes[key] ?? 0) }

    var carbonModifiers: UInt32 {
        Self.modifiers.reduce(0) { modifiers.contains($1.flag) ? $0 | UInt32($1.carbon) : $0 }
    }

    /// In the order macOS lists them.
    private static let modifiers: [(names: [String], flag: NSEvent.ModifierFlags, carbon: Int)] = [
        (["control", "ctrl"], .control, controlKey),
        (["option", "opt", "alt"], .option, optionKey),
        (["shift"], .shift, shiftKey),
        (["command", "cmd"], .command, cmdKey),
    ]

    private static let keyCodes: [String: Int] = [
        "tab": kVK_Tab, "space": kVK_Space, "escape": kVK_Escape, "`": kVK_ANSI_Grave,
        "return": kVK_Return, "delete": kVK_Delete, ",": kVK_ANSI_Comma, ".": kVK_ANSI_Period,
        "/": kVK_ANSI_Slash, ";": kVK_ANSI_Semicolon, "'": kVK_ANSI_Quote,
        "[": kVK_ANSI_LeftBracket, "]": kVK_ANSI_RightBracket, "\\": kVK_ANSI_Backslash,
        "-": kVK_ANSI_Minus, "=": kVK_ANSI_Equal,
        "a": kVK_ANSI_A, "b": kVK_ANSI_B, "c": kVK_ANSI_C, "d": kVK_ANSI_D, "e": kVK_ANSI_E,
        "f": kVK_ANSI_F, "g": kVK_ANSI_G, "h": kVK_ANSI_H, "i": kVK_ANSI_I, "j": kVK_ANSI_J,
        "k": kVK_ANSI_K, "l": kVK_ANSI_L, "m": kVK_ANSI_M, "n": kVK_ANSI_N, "o": kVK_ANSI_O,
        "p": kVK_ANSI_P, "q": kVK_ANSI_Q, "r": kVK_ANSI_R, "s": kVK_ANSI_S, "t": kVK_ANSI_T,
        "u": kVK_ANSI_U, "v": kVK_ANSI_V, "w": kVK_ANSI_W, "x": kVK_ANSI_X, "y": kVK_ANSI_Y,
        "z": kVK_ANSI_Z, "0": kVK_ANSI_0, "1": kVK_ANSI_1, "2": kVK_ANSI_2, "3": kVK_ANSI_3,
        "4": kVK_ANSI_4, "5": kVK_ANSI_5, "6": kVK_ANSI_6, "7": kVK_ANSI_7, "8": kVK_ANSI_8,
        "9": kVK_ANSI_9,
    ]
}
