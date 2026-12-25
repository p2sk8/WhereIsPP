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
        isExcluded(standardizedPath: URL(fileURLWithPath: path).standardizedFileURL.path, homePath: homePath)
    }

    /// Same check without the slow path clean-up, for paths that are already absolute and clean (such as Spotlight's).
    static func isExcluded(standardizedPath standardized: String, homePath: String) -> Bool {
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
    /// Longest time spent reading result paths, so broad queries stay fast.
    static let pathReadBudget: Duration = .milliseconds(150)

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

    /// Walks results in order and keeps those outside excluded folders, until `limit` usable ones are
    /// found or `shouldStop` says so. `limit` counts usable results only, never excluded ones.
    static func usableResults(
        count: Int,
        limit: Int,
        homePath: String,
        shouldStop: () -> Bool = { false },
        pathAt: (Int) -> String?
    ) -> [(index: Int, path: String)] {
        var found: [(index: Int, path: String)] = []
        for index in 0..<count {
            if found.count >= limit || shouldStop() { break }
            guard let path = pathAt(index),
                  !FilePathFilter.isExcluded(standardizedPath: path, homePath: homePath) else { continue }
            found.append((index, path))
        }
        return found
    }

    /// The folders directly inside home, without excluded ones such as `Library`. Items directly in home
    /// are not covered by these scopes; `ShallowFileIndexer` finds them.
    func searchScopes() -> [String] {
        let children = (try? FileManager.default.contentsOfDirectory(atPath: homePath)) ?? []
        let folders = children
            .map { homePath + "/" + $0 }
            .filter { !FilePathFilter.isExcluded(standardizedPath: $0, homePath: homePath) }
        return folders.isEmpty ? [homePath] : folders
    }

    /// Spotlight ignores `kMDItemPath` in a predicate, so excluded folders can only be skipped after the query.
    /// The query therefore has no result cap (a cap saves almost no time) and returns the newest files first;
    /// reading paths is the slow part, so that is what gets limited.
    public func search(query: String, limit: Int = 400) -> [FileItem] {
        guard let predicate = Self.buildSpotlightPredicate(for: query) else { return [] }
        // Asking for these up front avoids a separate slow lookup per file.
        let valueAttributes = [kMDItemContentType, kMDItemContentModificationDate] as CFArray
        let sortAttributes = [kMDItemContentModificationDate] as CFArray
        guard let mdQuery = MDQueryCreate(kCFAllocatorDefault, predicate as CFString, valueAttributes, sortAttributes) else {
            return []
        }
        MDQuerySetSortOptionFlagsForAttribute(
            mdQuery,
            kMDItemContentModificationDate,
            UInt32(kMDQueryReverseSortOrderFlag.rawValue)
        )

        MDQuerySetSearchScope(mdQuery, searchScopes() as CFArray, 0)

        let started = MDQueryExecute(mdQuery, CFOptionFlags(kMDQuerySynchronous.rawValue))
        guard started else { return [] }

        func path(at index: Int) -> String? {
            guard let rawPtr = MDQueryGetResultAtIndex(mdQuery, index) else { return nil }
            let mdItem = Unmanaged<MDItem>.fromOpaque(rawPtr).takeUnretainedValue()
            return MDItemCopyAttribute(mdItem, kMDItemPath) as? String
        }
        func value(_ attribute: CFString, at index: Int) -> AnyObject? {
            guard let rawPtr = MDQueryGetAttributeValueOfResultAtIndex(mdQuery, attribute, index) else { return nil }
            return Unmanaged<AnyObject>.fromOpaque(rawPtr).takeUnretainedValue()
        }

        let clock = ContinuousClock()
        let deadline = clock.now.advanced(by: Self.pathReadBudget)
        let usable = Self.usableResults(
            count: MDQueryGetResultCount(mdQuery),
            limit: limit,
            homePath: homePath,
            shouldStop: { Task.isCancelled || clock.now >= deadline },
            pathAt: path(at:)
        )

        return usable.map { index, path in
            FileItem(
                name: URL(fileURLWithPath: path).lastPathComponent,
                path: path,
                isDirectory: value(kMDItemContentType, at: index) as? String == "public.folder",
                modifiedAt: value(kMDItemContentModificationDate, at: index) as? Date
            )
        }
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

        var scored: [(file: FileItem, rank: (base: Int, total: Int, usage: AppUsageRecord?))] = []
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
            scored.append((item, (base, total, usage[item.path])))
        }

        scored.sort { lhs, rhs in
            FuzzyMatcher.ranksHigher(lhs.rank, rhs.rank, now: now)
                ?? (lhs.file.name.localizedCaseInsensitiveCompare(rhs.file.name) == .orderedAscending)
        }

        return scored.prefix(limit).map { ($0.file, $0.rank.total) }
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
