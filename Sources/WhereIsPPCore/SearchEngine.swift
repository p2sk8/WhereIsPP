import Foundation

public struct SearchEngine: Sendable {
    public let maxAppResults: Int
    public let maxSettingsResults: Int
    public let maxFileResults: Int
    public let maxRecentApps: Int

    public init(
        maxAppResults: Int = 8,
        maxSettingsResults: Int = 4,
        maxFileResults: Int = 6,
        maxRecentApps: Int = 7
    ) {
        self.maxAppResults = maxAppResults
        self.maxSettingsResults = maxSettingsResults
        self.maxFileResults = maxFileResults
        self.maxRecentApps = maxRecentApps
    }

    /// Computes immediate synchronous results (slash commands, calculator, apps, System Settings panes, and shallow-indexed files).
    public func instantResults(
        query: String,
        apps: [AppItem],
        usage: [String: AppUsageRecord],
        agentUsage: [AgentUsageLimit] = [],
        files: [FileItem] = [],
        recentSearches: [RecentSearchItem] = [],
        now: Date = Date()
    ) -> [SearchResult] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)

        if trimmed.isEmpty {
            return recentItems(apps: apps, files: files, usage: usage, recentSearches: recentSearches)
        }

        if let commandActions = SlashCommandParser.parse(query) {
            return expandCommandResults(commandActions, rawQuery: query, agentUsage: agentUsage)
        }

        var results: [SearchResult] = []

        if let math = MathEvaluator.evaluate(trimmed) {
            results.append(.calculator(math))
        }

        let matchedApps = matchApps(query: trimmed, apps: apps, usage: usage, now: now)
        let matchedSettings = matchSettings(query: trimmed, usage: usage, now: now)
        let matchedFiles = matchFiles(query: trimmed, candidates: files, usage: usage, now: now)

        let topAppScore = matchedApps.first.flatMap { item -> Int? in
            if case .app(_, let score) = item { return score }
            return nil
        } ?? 0
        let topSettingScore = matchedSettings.first.flatMap { item -> Int? in
            if case .setting(_, let score) = item { return score }
            return nil
        } ?? 0

        if topSettingScore > topAppScore {
            results.append(contentsOf: matchedSettings)
            results.append(contentsOf: matchedApps)
        } else {
            results.append(contentsOf: matchedApps)
            results.append(contentsOf: matchedSettings)
        }

        results.append(contentsOf: matchedFiles)

        return results
    }

    /// Computes complete results including dictionary lookup.
    /// Dictionary results appear below matching apps by default, or at the top when using `d ` / `define ` prefix.
    public func search(
        query: String,
        apps: [AppItem],
        usage: [String: AppUsageRecord],
        dictionaryProvider: DictionaryProviding = SystemDictionaryProvider(),
        now: Date = Date()
    ) -> [SearchResult] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return recentItems(apps: apps, files: [], usage: usage, recentSearches: [])
        }

        if let commandActions = SlashCommandParser.parse(query) {
            return expandCommandResults(commandActions, rawQuery: query, agentUsage: [])
        }

        let dictQuery = DictionaryLookup.parseQuery(trimmed)
        let dictEntry: DictionaryEntry? = {
            guard let dq = dictQuery else { return nil }
            // Skip dictionary if query evaluates as math (unless explicitly prefixed with `d`/`define`)
            if !dq.isExplicitPrefix && MathEvaluator.evaluate(trimmed) != nil {
                return nil
            }
            return dictionaryProvider.lookup(dq.term)
        }()

        let instant = instantResults(query: trimmed, apps: apps, usage: usage, now: now)
        return merge(instant: instant, dictionaryEntry: dictEntry, promoteDictionary: dictQuery?.isExplicitPrefix == true)
    }

    public func merge(
        instant: [SearchResult],
        fileResults: [SearchResult]? = nil,
        dictionaryEntry: DictionaryEntry?,
        promoteDictionary: Bool
    ) -> [SearchResult] {
        var merged = instant

        if let fileResults {
            // Replace any existing `.file` rows while preserving calculator, apps, and settings order
            merged.removeAll {
                if case .file = $0 { return true }
                return false
            }
            // Insert files right before any existing dictionary rows
            if let firstDictIdx = merged.firstIndex(where: {
                if case .dictionary = $0 { return true }
                return false
            }) {
                merged.insert(contentsOf: fileResults, at: firstDictIdx)
            } else {
                merged.append(contentsOf: fileResults)
            }
        }

        if let dictionaryEntry {
            merged.removeAll {
                if case .dictionary = $0 { return true }
                return false
            }
            if promoteDictionary {
                merged.insert(.dictionary(dictionaryEntry), at: 0)
            } else {
                merged.append(.dictionary(dictionaryEntry))
            }
        }

        return merged
    }

    /// When the same query is searched again (for example on reopen), keeps the file and dictionary rows
    /// already on screen until fresh ones arrive, so rows do not disappear and come back.
    public func keepingLateRows(
        from previous: [SearchResult],
        in instant: [SearchResult],
        promoteDictionary: Bool
    ) -> [SearchResult] {
        let files = previous.filter {
            if case .file = $0 { return true }
            return false
        }
        let dictionaryEntry = previous.lazy.compactMap { item -> DictionaryEntry? in
            if case .dictionary(let entry) = item { return entry }
            return nil
        }.first
        return merge(
            instant: instant,
            fileResults: files.isEmpty ? nil : files,
            dictionaryEntry: dictionaryEntry,
            promoteDictionary: promoteDictionary
        )
    }

    public func rankFiles(
        query: String,
        candidates: [FileItem],
        usage: [String: AppUsageRecord],
        now: Date = Date()
    ) -> [SearchResult] {
        matchFiles(query: query, candidates: candidates, usage: usage, now: now)
    }

    private func expandCommandResults(
        _ actions: [SlashCommandAction],
        rawQuery: String,
        agentUsage: [AgentUsageLimit]
    ) -> [SearchResult] {
        let trimmed = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        // Expand `/theme` or `/theme <filter>` directly into interactive theme rows
        if actions.count == 1,
           actions[0].definition.kind == .theme,
           (trimmed == "/theme" || trimmed.hasPrefix("/theme ")) {
            return AppTheme.matching(actions[0].argument).map { .themeOption($0) }
        }
        // Expand `/usage` into one row per limit
        if trimmed == "/usage", !agentUsage.isEmpty {
            return agentUsage.map { .agentUsage($0) }
        }
        return actions.map { .command($0) }
    }

    private func recentItems(
        apps: [AppItem],
        files: [FileItem],
        usage: [String: AppUsageRecord],
        recentSearches: [RecentSearchItem]
    ) -> [SearchResult] {
        var dated: [(SearchResult, Date)] = []

        for app in apps {
            if let record = usage[app.path] {
                dated.append((.app(app, score: 0), record.lastLaunched))
            }
        }

        for pane in SystemSettingsCatalog.allPanes {
            if let record = usage[pane.urlString] {
                dated.append((.setting(pane, score: 0), record.lastLaunched))
            }
        }

        var seenFilePaths = Set<String>()
        for file in files {
            if let record = usage[file.path] {
                seenFilePaths.insert(file.path)
                dated.append((.file(file, score: 0), record.lastLaunched))
            }
        }

        // Also include recently opened Spotlight files/folders not in shallowFiles (if they still exist)
        let appPaths = Set(apps.map(\.path))
        let fm = FileManager.default
        for (path, record) in usage {
            guard path.hasPrefix("/"),
                  !appPaths.contains(path),
                  !seenFilePaths.contains(path),
                  !FilePathFilter.shouldExclude(path: path) else {
                continue
            }
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: path, isDirectory: &isDir) else { continue }
            let url = URL(fileURLWithPath: path)
            let item = FileItem(name: url.lastPathComponent, path: path, isDirectory: isDir.boolValue)
            dated.append((.file(item, score: 0), record.lastLaunched))
        }

        for recent in recentSearches {
            dated.append((.recentSearch(recent), recent.timestamp))
        }

        dated.sort { $0.1 > $1.1 }
        return Array(dated.prefix(maxRecentApps).map(\.0))
    }

    private func matchApps(
        query: String,
        apps: [AppItem],
        usage: [String: AppUsageRecord],
        now: Date
    ) -> [SearchResult] {
        var scored: [(AppItem, Int)] = []
        scored.reserveCapacity(16)

        for app in apps {
            if let baseScore = FuzzyMatcher.match(query: query, target: app.name) {
                let bonus = FuzzyMatcher.frecencyBonus(for: usage[app.path], now: now)
                scored.append((app, baseScore + bonus))
            }
        }

        scored.sort { lhs, rhs in
            if lhs.1 != rhs.1 {
                return lhs.1 > rhs.1
            }
            return lhs.0.name.localizedCaseInsensitiveCompare(rhs.0.name) == .orderedAscending
        }

        return scored.prefix(maxAppResults).map { SearchResult.app($0.0, score: $0.1) }
    }

    private func matchSettings(
        query: String,
        usage: [String: AppUsageRecord],
        now: Date
    ) -> [SearchResult] {
        var scored: [(SettingsPaneItem, Int)] = []

        for pane in SystemSettingsCatalog.allPanes {
            if let baseScore = SystemSettingsCatalog.match(query: query, pane: pane) {
                let bonus = FuzzyMatcher.frecencyBonus(for: usage[pane.urlString], now: now)
                scored.append((pane, baseScore + bonus))
            }
        }

        scored.sort { lhs, rhs in
            if lhs.1 != rhs.1 {
                return lhs.1 > rhs.1
            }
            return lhs.0.title.localizedCaseInsensitiveCompare(rhs.0.title) == .orderedAscending
        }

        return scored.prefix(maxSettingsResults).map { SearchResult.setting($0.0, score: $0.1) }
    }

    private func matchFiles(
        query: String,
        candidates: [FileItem],
        usage: [String: AppUsageRecord],
        now: Date
    ) -> [SearchResult] {
        // Don't show files for explicit `d ` / `define ` dictionary lookups or math expressions
        if let dictQuery = DictionaryLookup.parseQuery(query), dictQuery.isExplicitPrefix {
            return []
        }
        if MathEvaluator.evaluate(query) != nil {
            return []
        }

        return FileRanker.rank(
            query: query,
            candidates: candidates,
            usage: usage,
            limit: maxFileResults,
            now: now
        ).map { SearchResult.file($0.0, score: $0.1) }
    }
}
