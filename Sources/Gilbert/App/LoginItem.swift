import Foundation
import ServiceManagement

/// Opening Gilbert when the user logs in. macOS keeps track of this, not Gilbert.
enum LoginItem {
    /// Only possible for the packaged app, not with `swift run`.
    static var isAvailable: Bool { Bundle.main.bundleURL.pathExtension == "app" }

    static var isOn: Bool { SMAppService.mainApp.status == .enabled }

    /// True if the user turned it off in System Settings, which only they can undo.
    static var needsApproval: Bool { SMAppService.mainApp.status == .requiresApproval }

    static func turn(on: Bool) throws {
        if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
    }

    static func openSystemSettings() { SMAppService.openSystemSettingsLoginItems() }
}
