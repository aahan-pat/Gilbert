import AppKit
import Carbon.HIToolbox

/// A keyboard shortcut that works while any app is focused.
///
/// Uses the system's hot key service, which only reports this one shortcut. The app
/// never sees other typing, so macOS doesn't ask for Accessibility permission.
@MainActor
public final class HotKey {
    static let signature: OSType = 0x474C_4254  // "GLBT"
    private static var actions: [UInt32: () -> Void] = [:]
    private static var nextID: UInt32 = 1
    private static var handler: EventHandlerRef?

    let id: UInt32
    private var reference: EventHotKeyRef?

    /// Registers a letter or number together with at least one of Control, Option or
    /// Command, so ordinary typing is never captured. Returns nil if that isn't the
    /// case, or if another app has reserved the shortcut.
    public convenience init?(
        key: Character, modifiers: NSEvent.ModifierFlags, action: @escaping () -> Void
    ) {
        guard let keyCode = Self.keyCodes[Character(key.lowercased())],
            !modifiers.isDisjoint(with: [.control, .option, .command])
        else { return nil }
        var carbonModifiers = 0
        if modifiers.contains(.control) { carbonModifiers |= controlKey }
        if modifiers.contains(.option) { carbonModifiers |= optionKey }
        if modifiers.contains(.command) { carbonModifiers |= cmdKey }
        if modifiers.contains(.shift) { carbonModifiers |= shiftKey }
        self.init(
            keyCode: UInt32(keyCode), modifiers: UInt32(carbonModifiers), action: action)
    }

    init?(keyCode: UInt32, modifiers: UInt32, action: @escaping () -> Void) {
        id = Self.nextID
        Self.nextID += 1
        guard Self.installHandler() else { return nil }
        let status = RegisterEventHotKey(
            keyCode, modifiers, EventHotKeyID(signature: Self.signature, id: id),
            GetEventDispatcherTarget(), OptionBits(kEventHotKeyExclusive), &reference)
        guard status == noErr else { return nil }
        Self.actions[id] = action
    }

    /// Releases the shortcut. Call this when it is no longer needed.
    public func unregister() {
        if let reference { UnregisterEventHotKey(reference) }
        reference = nil
        Self.actions[id] = nil
    }

    static let keyCodes: [Character: Int] = [
        "a": kVK_ANSI_A, "b": kVK_ANSI_B, "c": kVK_ANSI_C, "d": kVK_ANSI_D, "e": kVK_ANSI_E,
        "f": kVK_ANSI_F, "g": kVK_ANSI_G, "h": kVK_ANSI_H, "i": kVK_ANSI_I, "j": kVK_ANSI_J,
        "k": kVK_ANSI_K, "l": kVK_ANSI_L, "m": kVK_ANSI_M, "n": kVK_ANSI_N, "o": kVK_ANSI_O,
        "p": kVK_ANSI_P, "q": kVK_ANSI_Q, "r": kVK_ANSI_R, "s": kVK_ANSI_S, "t": kVK_ANSI_T,
        "u": kVK_ANSI_U, "v": kVK_ANSI_V, "w": kVK_ANSI_W, "x": kVK_ANSI_X, "y": kVK_ANSI_Y,
        "z": kVK_ANSI_Z, "0": kVK_ANSI_0, "1": kVK_ANSI_1, "2": kVK_ANSI_2, "3": kVK_ANSI_3,
        "4": kVK_ANSI_4, "5": kVK_ANSI_5, "6": kVK_ANSI_6, "7": kVK_ANSI_7, "8": kVK_ANSI_8,
        "9": kVK_ANSI_9,
    ]

    private static func installHandler() -> Bool {
        guard handler == nil else { return true }
        var pressed = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let status = InstallEventHandler(
            GetEventDispatcherTarget(),
            { _, event, _ in
                var hotKey = EventHotKeyID()
                let status = GetEventParameter(
                    event, EventParamName(kEventParamDirectObject),
                    EventParamType(typeEventHotKeyID), nil,
                    MemoryLayout<EventHotKeyID>.size, nil, &hotKey)
                guard status == noErr else { return status }
                let (signature, id) = (hotKey.signature, hotKey.id)
                // The system delivers these events on the main thread.
                return MainActor.assumeIsolated {
                    guard signature == HotKey.signature, let action = HotKey.actions[id] else {
                        return OSStatus(eventNotHandledErr)
                    }
                    action()
                    return noErr
                }
            }, 1, &pressed, nil, &handler)
        return status == noErr
    }
}
