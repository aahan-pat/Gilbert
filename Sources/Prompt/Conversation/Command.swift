import Foundation

/// Something typed that Gilbert does itself instead of sending it to Claude.
enum Command: String {
    case new = "/new"
    case exit = "/exit"
    case settings = "/settings"
    case usage = "/usage"
    case agents = "/agents"

    /// Nil unless the text is a command and nothing else.
    init?(_ text: String) {
        self.init(rawValue: text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased())
    }
}
