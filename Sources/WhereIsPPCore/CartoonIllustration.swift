import Foundation

/// Read-only lookup for local cartoon SVG illustrations bundled in the owner's `in-my-life` repo.
/// Only returns a URL when a cartoon illustration exists for the word (never Unsplash/Wikimedia photos).
public enum CartoonIllustration: Sendable {
    public static let defaultDirectory: URL = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("github/in-my-life/src/components/vocabulary/cartoons", isDirectory: true)

    public static func normalizedWord(_ raw: String) -> String? {
        let trimmed = raw
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        guard !trimmed.isEmpty,
              !trimmed.contains("/"),
              !trimmed.contains("\\"),
              !trimmed.contains("..") else {
            return nil
        }
        return trimmed
    }

    public static func url(
        for word: String,
        directory: URL = defaultDirectory
    ) -> URL? {
        guard let normalized = normalizedWord(word) else { return nil }
        let candidate = directory.appendingPathComponent("\(normalized).svg")
        guard FileManager.default.fileExists(atPath: candidate.path) else {
            return nil
        }
        return candidate
    }
}
