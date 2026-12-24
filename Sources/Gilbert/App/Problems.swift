/// Things the user should know about that would otherwise only be printed in Terminal.
/// The menu bar shows them until they're solved.
@MainActor
final class Problems {
    enum Source: Hashable, CaseIterable {
        case textboxKey, catKey, highlights, claude, login, settings, image
    }

    struct Problem {
        let text: String
        /// Opens the place where it can be solved, if there is one.
        let fix: (() -> Void)?
    }

    var onChange: (() -> Void)?
    private var problems: [Source: Problem] = [:]

    /// In a fixed order, so the menu doesn't jump around.
    var all: [Problem] { Source.allCases.compactMap { problems[$0] } }

    func report(_ text: String, from source: Source, fix: (() -> Void)? = nil) {
        print(text)
        problems[source] = Problem(text: text, fix: fix)
        onChange?()
    }

    func clear(_ source: Source) {
        guard problems.removeValue(forKey: source) != nil else { return }
        onChange?()
    }
}
