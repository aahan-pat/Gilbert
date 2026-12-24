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

    /// Registers the shortcut. Returns nil if another app has reserved it, or if it would
    /// get in the way of typing elsewhere.
    public convenience init?(_ shortcut: Shortcut, action: @escaping () -> Void) {
        guard shortcut.worksEverywhere else { return nil }
        self.init(
            keyCode: shortcut.keyCode, modifiers: shortcut.carbonModifiers, action: action)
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
