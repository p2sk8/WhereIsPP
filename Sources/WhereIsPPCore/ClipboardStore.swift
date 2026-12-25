import CryptoKit
import Foundation

/// One saved copy. The full content is in its own file; only a short preview stays in memory.
public struct ClipboardItem: Identifiable, Hashable, Codable, Sendable {
    public enum Kind: String, Codable, Sendable {
        case text, link, image
    }

    /// A hash of the content, so the same content always has the same id and cannot appear twice.
    public let id: String
    public let kind: Kind
    /// The start of the text, used for the row and for search. Empty for images.
    public let preview: String
    public let characterCount: Int
    public let pixelWidth: Int
    public let pixelHeight: Int
    public let sourceBundleID: String?
    public var copiedAt: Date
}

public struct ClipboardLimits: Sendable {
    public var maxItems = 100
    public var maxAge: TimeInterval = 7 * 24 * 60 * 60
    public var maxBytes = 10 * 1024 * 1024
    public var previewLength = 5_000

    public init() {}
}

/// Keeps the clipboard history in one folder that only the user can read: `history.json` plus one file per item.
public final class ClipboardStore {
    public let directory: URL
    public let limits: ClipboardLimits
    /// Newest first.
    public private(set) var items: [ClipboardItem] = []

    private var indexURL: URL { directory.appendingPathComponent("history.json") }
    private var contentDirectory: URL { directory.appendingPathComponent("content", isDirectory: true) }
    private let fileManager = FileManager.default

    public static var defaultDirectory: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/WhereIsPP/Clipboard", isDirectory: true)
    }

    public init(directory: URL = ClipboardStore.defaultDirectory, limits: ClipboardLimits = ClipboardLimits(), now: Date = Date()) {
        self.directory = directory
        self.limits = limits
        load(now: now)
    }

    // MARK: - Adding

    /// Returns false when the text is empty or too large.
    @discardableResult
    public func addText(_ text: String, source: String?, now: Date = Date()) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, text.utf8.count <= limits.maxBytes else { return false }
        return add(Data(text.utf8), now: now) { id in
            ClipboardItem(
                id: id,
                kind: Self.isLink(trimmed) ? .link : .text,
                preview: String(trimmed.prefix(limits.previewLength)),
                characterCount: text.count,
                pixelWidth: 0,
                pixelHeight: 0,
                sourceBundleID: source,
                copiedAt: now
            )
        }
    }

    /// `png` must already be PNG data. Returns false when it is too large.
    @discardableResult
    public func addImage(_ png: Data, width: Int, height: Int, source: String?, now: Date = Date()) -> Bool {
        guard !png.isEmpty, png.count <= limits.maxBytes else { return false }
        return add(png, now: now) { id in
            ClipboardItem(
                id: id,
                kind: .image,
                preview: "",
                characterCount: 0,
                pixelWidth: width,
                pixelHeight: height,
                sourceBundleID: source,
                copiedAt: now
            )
        }
    }

    private func add(_ data: Data, now: Date, makeItem: (String) -> ClipboardItem) -> Bool {
        let id = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        do {
            try prepareDirectories()
            try writePrivately(data, to: contentURL(for: id))
        } catch {
            return false
        }
        items.removeAll { $0.id == id }
        items.insert(makeItem(id), at: 0)
        prune(now: now)
        save()
        return true
    }

    // MARK: - Reading

    public func contentURL(for id: String) -> URL {
        contentDirectory.appendingPathComponent(id)
    }

    public func content(of item: ClipboardItem) -> Data? {
        try? Data(contentsOf: contentURL(for: item.id))
    }

    /// Every word typed must be in the text. Images are found by the word "image".
    public func search(_ query: String) -> [ClipboardItem] {
        let words = query.split(whereSeparator: \.isWhitespace)
        guard !words.isEmpty else { return items }
        return items.filter { item in
            let text = item.kind == .image ? "image" : item.preview
            return words.allSatisfy { text.localizedStandardContains($0) }
        }
    }

    // MARK: - Changing

    /// Puts an item the user copied again at the top.
    public func moveToTop(_ id: String, now: Date = Date()) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        var item = items.remove(at: index)
        item.copiedAt = now
        items.insert(item, at: 0)
        save()
    }

    public func remove(_ id: String) {
        items.removeAll { $0.id == id }
        try? fileManager.removeItem(at: contentURL(for: id))
        save()
    }

    public func removeAll() {
        items = []
        try? fileManager.removeItem(at: contentDirectory)
        try? fileManager.removeItem(at: indexURL)
    }

    /// Deletes what is too old, or over the item limit, from memory and from the disk.
    public func removeExpired(now: Date = Date()) {
        if prune(now: now) { save() }
    }

    @discardableResult
    private func prune(now: Date) -> Bool {
        let kept = items
            .filter { now.timeIntervalSince($0.copiedAt) < limits.maxAge }
            .prefix(limits.maxItems)
        guard kept.count != items.count else { return false }
        let keptIDs = Set(kept.map(\.id))
        for item in items where !keptIDs.contains(item.id) {
            try? fileManager.removeItem(at: contentURL(for: item.id))
        }
        items = Array(kept)
        return true
    }

    // MARK: - Disk

    private func load(now: Date) {
        if let data = try? Data(contentsOf: indexURL),
           let saved = try? JSONDecoder().decode([ClipboardItem].self, from: data) {
            items = saved
                .filter { fileManager.fileExists(atPath: contentURL(for: $0.id).path) }
                .sorted { $0.copiedAt > $1.copiedAt }
        }
        removeExpired(now: now)

        // Delete content that no listed item uses, so nothing stays on disk without being visible.
        let known = Set(items.map(\.id))
        for name in (try? fileManager.contentsOfDirectory(atPath: contentDirectory.path)) ?? [] where !known.contains(name) {
            try? fileManager.removeItem(at: contentDirectory.appendingPathComponent(name))
        }
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(items) else { return }
        try? prepareDirectories()
        try? writePrivately(data, to: indexURL)
    }

    private func prepareDirectories() throws {
        let ownerOnly: [FileAttributeKey: Any] = [.posixPermissions: 0o700]
        for url in [directory, contentDirectory] {
            try fileManager.createDirectory(at: url, withIntermediateDirectories: true, attributes: ownerOnly)
            try fileManager.setAttributes(ownerOnly, ofItemAtPath: url.path)
        }
        // Keeps the history out of Time Machine, so it really stays on this Mac only.
        var folder = directory
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? folder.setResourceValues(values)
    }

    private func writePrivately(_ data: Data, to url: URL) throws {
        try data.write(to: url, options: .atomic)
        try fileManager.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }

    private static func isLink(_ text: String) -> Bool {
        guard !text.contains(where: \.isWhitespace),
              let url = URL(string: text),
              let scheme = url.scheme?.lowercased(),
              ["http", "https"].contains(scheme) else { return false }
        return url.host?.isEmpty == false
    }
}
