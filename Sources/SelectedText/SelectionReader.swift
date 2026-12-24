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
        /// The app is only now starting to share its text. Try `read(from:)` again shortly.
        case notReady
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

    /// Opens Privacy & Security in System Settings, on the right page where that's possible.
    public static func openSettingsPage() {
        var address = "x-apple.systempreferences:com.apple.preference.security"
        if #unavailable(macOS 27.3) { address += "?Privacy_Accessibility" }
        if let url = URL(string: address) { NSWorkspace.shared.open(url) }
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
        return readWaiting(from: app.processIdentifier)
    }

    /// Gives an app that isn't ready a moment, too short to notice. VS Code stops sharing
    /// once the textbox has the keyboard, so trying again later isn't enough for it.
    static func readWaiting(from process: pid_t) -> Result {
        let end = Date.now + 0.2
        var result = read(from: process)
        while result == .notReady, .now < end {
            usleep(20_000)
            result = read(from: process)
        }
        return result
    }

    /// The highlighted text in a certain app, even if it's no longer the one in use.
    public static func read(from process: pid_t) -> Result {
        let app = AXUIElementCreateApplication(process)
        // Chrome, and apps built on it such as VS Code, share nothing until something asks
        // what kind of element the app is. Electron apps also have a switch for it. Either
        // takes them a moment. Other apps ignore this.
        AXUIElementSetAttributeValue(app, "AXManualAccessibility" as CFString, kCFBooleanTrue)
        _ = value(kAXRoleAttribute, of: app)

        var focused: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(
            app, kAXFocusedUIElementAttribute as CFString, &focused)
        // With permission for only some apps, the others answer this way.
        guard status != .apiDisabled else { return .notAllowed }
        guard status != .noValue else { return .notReady }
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
