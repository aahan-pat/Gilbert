import Foundation

/// Finds and deletes the conversations Claude Code saves for Gilbert, and only those.
///
/// Gilbert notes each conversation's ID in its own folder while it is open. Any note
/// left behind by a copy of Gilbert that didn't quit normally is cleaned up later.
struct SavedConversations {
    /// Where Gilbert keeps its notes.
    let notes: URL
    /// Claude Code's folder of saved conversations.
    let projects: URL

    func note(_ id: UUID) throws {
        try FileManager.default.createDirectory(at: notes, withIntermediateDirectories: true)
        try Data("\(getpid())".utf8).write(to: notes.appending(path: Self.name(id)))
    }

    func exists(_ id: UUID) -> Bool {
        files(for: id).contains { $0.pathExtension == "jsonl" }
    }

    func delete(_ id: UUID) {
        for file in files(for: id) { try? FileManager.default.removeItem(at: file) }
        // Keep the note if anything is left, so the next launch tries again.
        if files(for: id).isEmpty {
            try? FileManager.default.removeItem(at: notes.appending(path: Self.name(id)))
        }
    }

    /// Deletes conversations whose copy of Gilbert is no longer running.
    func deleteLeftovers() {
        for note in contents(of: notes) {
            guard let id = UUID(uuidString: note.lastPathComponent),
                let text = try? String(contentsOf: note, encoding: .utf8),
                let owner = pid_t(text), owner > 0, kill(owner, 0) != 0
            else { continue }
            delete(id)
        }
    }

    /// Claude Code names a conversation's file, and sometimes a folder, after its ID.
    private func files(for id: UUID) -> [URL] {
        let name = Self.name(id)
        return contents(of: projects)
            .flatMap { [$0.appending(path: name + ".jsonl"), $0.appending(path: name)] }
            .filter { FileManager.default.fileExists(atPath: $0.path) }
    }

    private func contents(of folder: URL) -> [URL] {
        (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil))
            ?? []
    }

    static func name(_ id: UUID) -> String { id.uuidString.lowercased() }
}
