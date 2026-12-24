import Foundation

/// Holds the current settings and saves the ones that differ from the defaults, so
/// defaults that change later still reach everything the user hasn't touched.
@MainActor
public final class SettingsStore: ObservableObject {
    @Published public var settings: Settings {
        didSet {
            guard settings != oldValue else { return }
            save()
            onChange?(oldValue)
        }
    }
    /// Called after a change, with the settings from before it.
    public var onChange: ((Settings) -> Void)?

    /// Called after saving, with the reason if it didn't work.
    public var onSave: ((String?) -> Void)?

    /// Whether Gilbert opens at login. macOS keeps this one, so it isn't in `settings`. Nil
    /// when it can't be changed, which hides it from the menu.
    @Published public var opensAtLogin: Bool?
    /// Called when the user switches it. Set `opensAtLogin` to the outcome.
    public var onOpensAtLogin: ((Bool) -> Void)?

    public let defaults: Settings
    private let file: URL

    // What the menu is showing.
    @Published var page = Settings.Page.cat
    /// The next key pressed will be used for this.
    @Published var recording: KeyAction? {
        didSet { if (recording == nil) != (oldValue == nil) { onRecording?() } }
    }
    public var isRecording: Bool { recording != nil }
    /// Shown under the keys when one can't be used.
    @Published public var shortcutProblem: String?
    /// The fonts to choose from.
    @Published public var fonts: [String] = []
    /// Called when recording a shortcut starts or ends.
    public var onRecording: (() -> Void)?

    /// - Parameter file: Where changes are kept.
    public init(defaults: Settings, file: URL) {
        self.defaults = defaults
        self.file = file
        settings = Self.load(file, over: defaults)
    }

    /// Turns to the page with the keys.
    public func showKeys() { page = .keys }

    func resetPage() { settings.reset(page, to: defaults) }

    // MARK: - Saving

    private func save() {
        guard let now = Self.dictionary(settings), let before = Self.dictionary(defaults) else {
            return
        }
        let changed = now.filter { name, value in
            (value as? NSObject) != (before[name] as? NSObject)
        }
        do {
            try FileManager.default.createDirectory(
                at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            let data = try JSONSerialization.data(
                withJSONObject: changed, options: [.prettyPrinted, .sortedKeys])
            try data.write(to: file, options: .atomic)
            onSave?(nil)
        } catch {
            onSave?(error.localizedDescription)
        }
    }

    /// Skips any saved value that no longer makes sense instead of losing them all.
    private static func load(_ file: URL, over defaults: Settings) -> Settings {
        guard let data = try? Data(contentsOf: file),
            let saved = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            var values = dictionary(defaults)
        else { return defaults }
        var settings = defaults
        for (name, value) in saved where values[name] != nil {
            let before = values[name]
            values[name] = value
            if let data = try? JSONSerialization.data(withJSONObject: values),
                let decoded = try? JSONDecoder().decode(Settings.self, from: data)
            {
                settings = decoded
            } else {
                values[name] = before
            }
        }
        return settings
    }

    private static func dictionary(_ settings: Settings) -> [String: Any]? {
        guard let data = try? JSONEncoder().encode(settings) else { return nil }
        return try? JSONSerialization.jsonObject(with: data) as? [String: Any]
    }
}
