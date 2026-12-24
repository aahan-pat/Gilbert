import AppKit
import PromptBox
import SettingsMenu

/// The keys that work in every app. Each one does the same as an item in the menu bar.
@MainActor
final class GlobalKeys {
    typealias KeySetting = WritableKeyPath<Settings, String>

    private struct Entry {
        let setting: KeySetting
        let item: MenuItem
        /// Completes "Press Option + Tab to ...".
        let purpose: String
    }

    private let store: SettingsStore
    private var entries: [Entry] = []
    private var hotKeys: [KeySetting: HotKey] = [:]
    private var isRestoring = false

    init(store: SettingsStore) {
        self.store = store
    }

    /// Adds a key. It starts working after `register()`.
    func add(_ setting: KeySetting, item: MenuItem, purpose: String) {
        entries.append(Entry(setting: setting, item: item, purpose: purpose))
    }

    /// Starts using every key that isn't in use yet.
    func register() {
        for entry in entries where hotKeys[entry.setting] == nil { register(entry) }
    }

    /// Lets go of every key, so other apps receive them again.
    func release() {
        hotKeys.values.forEach { $0.unregister() }
        hotKeys = [:]
    }

    /// Starts using changed keys. Goes back to the old one if another app has the new one.
    func change(from old: Settings) {
        let changed = entries.map(\.setting).filter {
            store.settings[keyPath: $0] != old[keyPath: $0]
        }
        guard !changed.isEmpty, !isRestoring else { return }
        release()
        register()
        for setting in changed where hotKeys[setting] == nil {
            let text = store.settings[keyPath: setting]
            isRestoring = true
            store.settings[keyPath: setting] = old[keyPath: setting]
            isRestoring = false
            store.shortcutProblem = "\(Shortcut(text)?.name ?? text) is already used"
        }
        register()
    }

    private func register(_ entry: Entry) {
        let text = store.settings[keyPath: entry.setting]
        guard let shortcut = Shortcut(text) else {
            return print("\"\(text)\" isn't a key Gilbert can use.")
        }
        entry.item.keyEquivalent = shortcut.menuKey
        entry.item.keyEquivalentModifierMask = shortcut.modifiers
        hotKeys[entry.setting] = HotKey(shortcut) { [item = entry.item] in item.choose() }
        if hotKeys[entry.setting] == nil {
            print("Can't use \(shortcut.name). Another app or copy of Gilbert may be using it.")
        } else {
            print("Press \(shortcut.name) to \(entry.purpose).")
        }
    }
}
