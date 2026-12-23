import CoreServices
import Foundation

public struct FileItem: Identifiable, Hashable, Sendable, Codable {
    public let id: String
    public let name: String
    public let path: String
    public let isDirectory: Bool
    public let modifiedAt: Date?

    public init(
        name: String,
        path: String,
        isDirectory: Bool,
        modifiedAt: Date? = nil
    ) {
        let standardized = URL(fileURLWithPath: path).standardizedFileURL.path
        self.id = standardized
        self.name = name
        self.path = standardized
        self.isDirectory = isDirectory
        self.modifiedAt = modifiedAt
    }

    public var url: URL {
        URL(fileURLWithPath: path)
    }

    /// Parent directory formatted with `~` when inside the user's home folder.
    public func displayParentPath(homePath: String = FileManager.default.homeDirectoryForCurrentUser.standardizedFileURL.path) -> String {
        let parent = URL(fileURLWithPath: path).deletingLastPathComponent().standardizedFileURL.path
        if parent == homePath {
            return "~"
        }
        let prefix = homePath.hasSuffix("/") ? homePath : homePath + "/"
        if parent.hasPrefix(prefix) {
            return "~/" + parent.dropFirst(prefix.count)
        }
        return parent
    }
}

public protocol FileSearching: Sendable {
    func search(query: String, limit: Int) -> [FileItem]
}

public enum FilePathFilter: Sendable {
    public static let excludedComponentNames: Set<String> = [
        "Library",
        "node_modules",
        ".git",
        ".build",
        ".swiftpm",
        "DerivedData",
        ".Trash",
        "__pycache__",
        ".next",
        ".cache",
        "Pods",
        "Carthage",
        "xcuserdata"
    ]

    /// Returns `true` when a path should be excluded from launcher file results.
    public static func shouldExclude(path: String, homePath: String = FileManager.default.homeDirectoryForCurrentUser.standardizedFileURL.path) -> Bool {
        let standardized = URL(fileURLWithPath: path).standardizedFileURL.path
        if standardized.lowercased().hasSuffix(".app") {
            return true
        }
        if standardized.contains(".app/") {
            return true
        }

        // Inspect components relative to home when inside home, otherwise all components
        let relativePath: String
        let homePrefix = homePath.hasSuffix("/") ? homePath : homePath + "/"
        if standardized.hasPrefix(homePrefix) {
            relativePath = String(standardized.dropFirst(homePrefix.count))
        } else {
            relativePath = standardized
        }

        let components = relativePath.split(separator: "/").map(String.init)
        for component in components {
            if component.hasPrefix(".") {
                return true
            }
            if excludedComponentNames.contains(component) {
                return true
            }
        }
        return false
    }
}

/// Fast shallow indexer for common personal folders so acronym/fuzzy matching works instantly.
public final class ShallowFileIndexer: Sendable {
    public struct Root: Sendable {
        public let url: URL
        public let maxDepth: Int

        public init(url: URL, maxDepth: Int) {
            self.url = url
            self.maxDepth = maxDepth
        }
    }

    public static func defaultRoots(home: URL = FileManager.default.homeDirectoryForCurrentUser) -> [Root] {
        [
            Root(url: home, maxDepth: 1),
            Root(url: home.appendingPathComponent("Desktop", isDirectory: true), maxDepth: 2),
            Root(url: home.appendingPathComponent("Documents", isDirectory: true), maxDepth: 2),
            Root(url: home.appendingPathComponent("Downloads", isDirectory: true), maxDepth: 1),
            Root(url: home.appendingPathComponent("github", isDirectory: true), maxDepth: 2),
            Root(url: home.appendingPathComponent("Projects", isDirectory: true), maxDepth: 2),
            Root(url: home.appendingPathComponent("Developer", isDirectory: true), maxDepth: 2)
        ]
    }

    private let roots: [Root]
    private let homePath: String

    public init(
        roots: [Root] = ShallowFileIndexer.defaultRoots(),
        homePath: String = FileManager.default.homeDirectoryForCurrentUser.standardizedFileURL.path
    ) {
        self.roots = roots
        self.homePath = homePath
    }

    public func scan() -> [FileItem] {
        let fm = FileManager.default
        var found: [String: FileItem] = [:]

        for root in roots {
            guard fm.fileExists(atPath: root.url.path) else { continue }
            scanDirectory(root.url, depth: 1, maxDepth: root.maxDepth, fileManager: fm, into: &found)
        }

        return Array(found.values)
    }

    private func scanDirectory(
        _ directory: URL,
        depth: Int,
        maxDepth: Int,
        fileManager: FileManager,
        into results: inout [String: FileItem]
    ) {
        guard depth <= maxDepth else { return }

        guard let entries = try? fileManager.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: [.isDirectoryKey, .isPackageKey, .contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) else {
            return
        }

        for url in entries {
            let path = url.standardizedFileURL.path
            if FilePathFilter.shouldExclude(path: path, homePath: homePath) {
                continue
            }

            let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey, .contentModificationDateKey])
            let isPackage = values?.isPackage ?? false
            let isDirectory = (values?.isDirectory ?? false) && !isPackage
            let name = url.lastPathComponent
            guard !name.isEmpty else { continue }

            let item = FileItem(
                name: name,
                path: path,
                isDirectory: isDirectory,
                modifiedAt: values?.contentModificationDate
            )
            results[item.path] = item

            if isDirectory && depth < maxDepth {
                scanDirectory(url, depth: depth + 1, maxDepth: maxDepth, fileManager: fileManager, into: &results)
            }
        }
    }
}

/// Queries macOS's built-in Spotlight metadata index (`MDQuery`) scoped to the user's home folder.
/// Runs synchronously on a background thread; read-only and requires no custom filesystem crawling.
public struct SpotlightFileSearcher: FileSearching, Sendable {
    private let scopeURL: URL
    private let homePath: String

    public init(scopeURL: URL = FileManager.default.homeDirectoryForCurrentUser) {
        self.scopeURL = scopeURL
        self.homePath = scopeURL.standardizedFileURL.path
    }

    public static func buildSpotlightPredicate(for rawQuery: String) -> String? {
        let trimmed = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2, trimmed.count <= 80 else { return nil }

        let tokens = trimmed
            .split(whereSeparator: { $0.isWhitespace })
            .map { escapeQueryToken(String($0)) }
            .filter { !$0.isEmpty }
        guard !tokens.isEmpty else { return nil }

        let tokenClauses = tokens.map { token in
            "(kMDItemFSName == \"*\(token)*\"cd || kMDItemDisplayName == \"*\(token)*\"cd)"
        }
        let namePredicate = tokenClauses.joined(separator: " && ")
        return "(\(namePredicate)) && kMDItemContentType != \"com.apple.application-bundle\""
    }

    private static func escapeQueryToken(_ token: String) -> String {
        var result = ""
        result.reserveCapacity(token.count)
        for ch in token {
            switch ch {
            case "\\", "\"", "'", "*":
                result.append("\\")
                result.append(ch)
            default:
                result.append(ch)
            }
        }
        return result
    }

    public func search(query: String, limit: Int = 40) -> [FileItem] {
        guard let predicate = Self.buildSpotlightPredicate(for: query) else { return [] }
        guard let mdQuery = MDQueryCreate(kCFAllocatorDefault, predicate as CFString, nil, nil) else {
            return []
        }

        MDQuerySetSearchScope(mdQuery, [scopeURL.path as CFString] as CFArray, 0)
        MDQuerySetMaxCount(mdQuery, max(limit * 3, 60))

        let started = MDQueryExecute(mdQuery, CFOptionFlags(kMDQuerySynchronous.rawValue))
        guard started else { return [] }

        let total = MDQueryGetResultCount(mdQuery)
        var items: [FileItem] = []
        items.reserveCapacity(min(total, limit))

        for index in 0..<total {
            guard items.count < limit else { break }
            guard let rawPtr = MDQueryGetResultAtIndex(mdQuery, index) else { continue }
            let mdItem = Unmanaged<MDItem>.fromOpaque(rawPtr).takeUnretainedValue()

            guard let pathRef = MDItemCopyAttribute(mdItem, kMDItemPath) as? String else { continue }
            if FilePathFilter.shouldExclude(path: pathRef, homePath: homePath) {
                continue
            }

            let url = URL(fileURLWithPath: pathRef)
            let name = (MDItemCopyAttribute(mdItem, kMDItemFSName) as? String) ?? url.lastPathComponent
            guard !name.isEmpty else { continue }

            let contentType = MDItemCopyAttribute(mdItem, kMDItemContentType) as? String
            let isDirectory = (contentType == "public.folder")
            let modified = (MDItemCopyAttribute(mdItem, kMDItemContentModificationDate) as? Date)
                ?? (MDItemCopyAttribute(mdItem, kMDItemLastUsedDate) as? Date)

            items.append(FileItem(
                name: name,
                path: pathRef,
                isDirectory: isDirectory,
                modifiedAt: modified
            ))
        }

        return items
    }
}

public enum FileRanker: Sendable {
    /// Scores and deduplicates file/folder candidates using fuzzy matching, folder preference, recency, and usage.
    public static func rank(
        query: String,
        candidates: [FileItem],
        usage: [String: AppUsageRecord],
        limit: Int = 6,
        now: Date = Date()
    ) -> [(FileItem, Int)] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else { return [] }

        var uniqueByPath: [String: FileItem] = [:]
        uniqueByPath.reserveCapacity(candidates.count)
        for item in candidates {
            if uniqueByPath[item.path] == nil {
                uniqueByPath[item.path] = item
            }
        }

        let tokens = trimmed
            .lowercased()
            .split(whereSeparator: { $0.isWhitespace })
            .map(String.init)

        var scored: [(FileItem, Int)] = []
        scored.reserveCapacity(uniqueByPath.count)

        for item in uniqueByPath.values {
            guard let base = matchScore(query: trimmed, tokens: tokens, item: item) else {
                continue
            }

            // Keep fuzzy matches tight for files so unrelated noise doesn't flood short queries
            if trimmed.count == 2 && base < 4_000 {
                continue
            }

            var total = base
            if item.isDirectory {
                total += 220
            }
            if let modified = item.modifiedAt {
                let daysAgo = max(0, now.timeIntervalSince(modified) / 86_400.0)
                if daysAgo < 1 {
                    total += 260
                } else if daysAgo < 7 {
                    total += 160
                } else if daysAgo < 30 {
                    total += 80
                }
            }
            total += FuzzyMatcher.frecencyBonus(for: usage[item.path], now: now)
            scored.append((item, total))
        }

        scored.sort { lhs, rhs in
            if lhs.1 != rhs.1 {
                return lhs.1 > rhs.1
            }
            return lhs.0.name.localizedCaseInsensitiveCompare(rhs.0.name) == .orderedAscending
        }

        return Array(scored.prefix(limit))
    }

    private static func matchScore(query: String, tokens: [String], item: FileItem) -> Int? {
        // Match against both full filename ("report.pdf") and stem ("report")
        let stem = item.isDirectory
            ? item.name
            : URL(fileURLWithPath: item.name).deletingPathExtension().lastPathComponent

        var best = FuzzyMatcher.match(query: query, target: item.name)
        if !stem.isEmpty && stem != item.name, let stemScore = FuzzyMatcher.match(query: query, target: stem) {
            best = max(best ?? 0, stemScore)
        }

        // Multi-word query fallback: every token matches filename or immediate parent folder
        if best == nil && tokens.count >= 2 {
            let parentName = URL(fileURLWithPath: item.path).deletingLastPathComponent().lastPathComponent.lowercased()
            let lowerName = item.name.lowercased()
            let allMatch = tokens.allSatisfy { lowerName.contains($0) || parentName.contains($0) }
            if allMatch {
                best = 2_400
            }
        }

        return best
    }
}
