import AppKit
import ApplicationServices

/// Reads the text highlighted in the app in use.
///
/// Uses macOS's Accessibility features, which need the user's permission. It only looks
/// when asked, and never presses keys or touches the clipboard.
@MainActor
public enum SelectionReader {
    public enum Result: Equatable {
        case text(String)
        /// Nothing is highlighted, or the app doesn't share it.
        case nothing
        /// The user hasn't allowed reading from this app.
        case notAllowed
    }

    /// Whether the user has allowed this for at least some apps, on `settingsPage`. The
    /// permission belongs to `permissionHolder`.
    public static var isAllowed: Bool { AXIsProcessTrusted() }

    /// The page in System Settings > Privacy & Security with this permission. macOS 27.3
    /// moved ordinary apps out of Accessibility, and lets the user pick which apps can be read.
    public static var settingsPage: String {
        if #available(macOS 27.3, *) { "System & App Protection Override" } else { "Accessibility" }
    }

    /// The name of the app that needs the permission: the one Gilbert was started from,
    /// such as Terminal, or Gilbert itself when opened on its own.
    public static let permissionHolder: String = {
        var process = ProcessInfo.processInfo.processIdentifier
        var name = ProcessInfo.processInfo.processName
        while let parent = parent(of: process), parent > 1 {
            process = parent
            if let app = NSRunningApplication(processIdentifier: process)?.localizedName {
                name = app
            }
        }
        return name
    }()

    private static func parent(of process: pid_t) -> pid_t? {
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.stride
        var request = [CTL_KERN, KERN_PROC, KERN_PROC_PID, process]
        guard sysctl(&request, 4, &info, &size, nil, 0) == 0, size > 0 else { return nil }
        return info.kp_eproc.e_ppid
    }

    /// Shows macOS's own message about the permission, unless it's already allowed. From
    /// macOS 27.3 it may show nothing, and the app has to be added in Settings by hand.
    public static func askForPermission() {
        // The named constant isn't safe to use from Swift 6, so this is its value.
        _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
    }

    /// The highlighted text. Call this before showing anything that takes the keyboard.
    public static func read() -> Result {
        guard let app = NSWorkspace.shared.frontmostApplication,
            app.processIdentifier != ProcessInfo.processInfo.processIdentifier
        else { return .nothing }
        // Don't let an app that has stopped responding hold up Gilbert.
        AXUIElementSetMessagingTimeout(AXUIElementCreateSystemWide(), 0.25)
        return read(from: app.processIdentifier)
    }

    static func read(from process: pid_t) -> Result {
        let app = AXUIElementCreateApplication(process)
        // Apps built with Electron, such as VS Code, share nothing until asked. It takes
        // them a moment, so the first try in each app may find nothing. Others ignore this.
        AXUIElementSetAttributeValue(app, "AXManualAccessibility" as CFString, kCFBooleanTrue)

        var focused: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(
            app, kAXFocusedUIElementAttribute as CFString, &focused)
        // With permission for only some apps, the others answer this way.
        guard status != .apiDisabled else { return .notAllowed }
        guard let focused, CFGetTypeID(focused) == AXUIElementGetTypeID() else {
            return .nothing
        }
        let element = focused as! AXUIElement
        guard value(kAXSubroleAttribute, of: element) as? String != kAXSecureTextFieldSubrole
        else { return .nothing }  // A password.
        if let text = value(kAXSelectedTextAttribute, of: element) as? String, !text.isEmpty {
            return .text(text)
        }
        // Web pages describe what's highlighted as a range, then turn it into text.
        guard let range = value("AXSelectedTextMarkerRange", of: element) else {
            return .nothing
        }
        var text: CFTypeRef?
        AXUIElementCopyParameterizedAttributeValue(
            element, "AXStringForTextMarkerRange" as CFString, range, &text)
        return (text as? String).map(Result.text) ?? .nothing
    }

    private static func value(_ name: String, of element: AXUIElement) -> CFTypeRef? {
        var value: CFTypeRef?
        AXUIElementCopyAttributeValue(element, name as CFString, &value)
        return value
    }
}
