import AppKit

extension PromptBox {
    /// Makes every .ttf and .otf file in a folder available to this app by name.
    /// Returns one PostScript name for each: the regular style if it has several.
    @discardableResult
    public static func loadFonts(from folder: URL) -> [String] {
        let files = try? FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: nil)
        let fonts = (files ?? []).filter {
            ["ttf", "otf"].contains($0.pathExtension.lowercased())
        }
        return fonts.compactMap { file -> String? in
            CTFontManagerRegisterFontsForURL(file as CFURL, .process, nil)
            let found = CTFontManagerCreateFontDescriptorsFromURL(file as CFURL)
            let names = (found as? [CTFontDescriptor] ?? []).compactMap {
                CTFontDescriptorCopyAttribute($0, kCTFontNameAttribute) as? String
            }
            return names.first { $0.hasSuffix("-Regular") } ?? names.first
        }.sorted()
    }
}
