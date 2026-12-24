import AppKit
import Testing

@testable import SettingsMenu

@MainActor private func withFile(_ test: (URL) throws -> Void) rethrows {
    let folder = URL.temporaryDirectory.appending(path: "Gilbert \(UUID())")
    defer { try? FileManager.default.removeItem(at: folder) }
    try test(folder.appending(path: "Settings.json"))
}

@MainActor @Test func savesOnlyWhatDiffersFromTheDefaults() throws {
    try withFile { file in
        var defaults = Settings()
        let store = SettingsStore(defaults: defaults, file: file)
        store.settings.fontSize = 30
        store.settings.showsImage = false
        store.settings.maxLines = 5
        store.settings.maxLines = defaults.maxLines
        let saved = try JSONSerialization.jsonObject(with: Data(contentsOf: file))
        #expect(Set((saved as? [String: Any])?.keys ?? [:].keys) == ["fontSize", "showsImage"])

        defaults.model = "opus"  // A default that changes later still gets through.
        let next = SettingsStore(defaults: defaults, file: file)
        #expect(next.settings.fontSize == 30 && !next.settings.showsImage)
        #expect(next.settings.model == "opus")
    }
}

@MainActor @Test func skipsSavedValuesThatMakeNoSense() throws {
    try withFile { file in
        try FileManager.default.createDirectory(
            at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(#"{"fontSize": "big", "old": 1, "model": "haiku"}"#.utf8).write(to: file)
        let store = SettingsStore(defaults: Settings(), file: file)
        #expect(store.settings.model == "haiku")
        #expect(store.settings.fontSize == Settings().fontSize)

        try Data("not json".utf8).write(to: file)
        #expect(SettingsStore(defaults: Settings(), file: file).settings == Settings())
    }
}

/// Every setting must belong to a page, or Reset would lose changes on other pages.
@Test func resettingAPageLeavesTheOthersAlone() throws {
    var defaults = Settings()
    let encoded = try JSONEncoder().encode(defaults)
    var values = try #require(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
    for (name, value) in values {
        if value is String {
            values[name] = "changed"
        } else if let number = value as? NSNumber {
            let isBool = CFGetTypeID(number) == CFBooleanGetTypeID()
            values[name] = isBool ? !number.boolValue : number.doubleValue + 1
        }
    }
    let changed = try JSONDecoder().decode(
        Settings.self, from: JSONSerialization.data(withJSONObject: values.filter { _ in true }))
    #expect(changed != defaults)

    var settings = changed
    settings.reset(.color, to: defaults)
    var expected = changed
    expected.textColor = defaults.textColor
    expected.accentColor = defaults.accentColor
    expected.commandColor = defaults.commandColor
    expected.dimmedOpacity = defaults.dimmedOpacity
    expected.glowStrength = defaults.glowStrength
    #expect(settings == expected)

    for page in Settings.Page.allCases { settings.reset(page, to: defaults) }
    #expect(settings == defaults)
    defaults.model = ""
}

@Test func colorsCanBeWrittenAndRead() throws {
    #expect(NSColor(hex: "#FFB5BF")?.hex == "#FFB5BF")
    #expect(NSColor(hex: "1a1a1a")?.hex == "#1A1A1A")
    for bad in ["", "#FFF", "#GGGGGG", "#FFB5BF0", "pink"] { #expect(NSColor(hex: bad) == nil) }
}

@MainActor @Test func steppersLandOnEvenSteps() {
    func next(_ value: Double, _ direction: Double) -> Double {
        PixelStepper.next(value, direction: direction, step: 0.25, range: 0.5...2)
    }
    #expect(next(1, 1) == 1.25 && next(1, -1) == 0.75)
    #expect(next(1.1, 1) == 1.25 && next(1.1, -1) == 1)
    #expect(next(2, 1) == 2 && next(0.5, -1) == 0.5)
}

@MainActor @Test func reportsWhetherSavingWorked() {
    var results: [Bool] = []
    let file = URL.temporaryDirectory.appending(path: "Gilbert \(UUID())/Settings.json")
    defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
    for place in [file, URL(filePath: "/dev/null/Settings.json")] {
        let store = SettingsStore(defaults: Settings(), file: place)
        store.onSave = { results.append($0 == nil) }
        store.settings.fontSize = 30
    }
    #expect(results == [true, false])
}
