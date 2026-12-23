import AppKit
import Foundation
import Observation
import WhereIsPPCore

@MainActor
@Observable
final class LauncherViewModel {
    var query: String = "" {
        didSet {
            if oldValue != query {
                expandedDictionary = nil
                scheduleSearch()
            }
        }
    }

    var results: [SearchResult] = []
    var selectedIndex: Int = 0
    var expandedDictionary: DictionaryEntry?
    var toastMessage: String?
    var isIndexing: Bool = false
    var indexedAppCount: Int = 0

    @ObservationIgnored var onRequestHide: (() -> Void)?
    @ObservationIgnored var onPreferredHeightChange: ((CGFloat) -> Void)?

    @ObservationIgnored private let indexer = AppIndexer()
    @ObservationIgnored private let usageStore = UsageStore()
    @ObservationIgnored private let searchEngine = SearchEngine(maxAppResults: 8, maxRecentApps: 5)
    @ObservationIgnored private let dictionaryProvider = SystemDictionaryProvider()

    @ObservationIgnored private var apps: [AppItem] = []
    @ObservationIgnored private var usage: [String: AppUsageRecord] = [:]
    @ObservationIgnored private var dictionaryTask: Task<Void, Never>?
    @ObservationIgnored private var toastTask: Task<Void, Never>?
    @ObservationIgnored private var directoryWatcher: DirectoryWatcher?

    init() {
        usage = usageStore.loadAll()
        reindexApps()
        startWatchingAppDirectories()
    }

    func reindexApps() {
        isIndexing = true
        let indexer = self.indexer
        Task.detached(priority: .userInitiated) {
            let scanned = indexer.scanApplications()
            await MainActor.run { [weak self] in
                guard let self else { return }
                self.apps = scanned
                self.indexedAppCount = scanned.count
                self.isIndexing = false
                self.scheduleSearch()
            }
        }
    }

    func prepareForDisplay() {
        expandedDictionary = nil
        toastMessage = nil
        query = ""
        scheduleSearch()
    }

    var selectedResult: SearchResult? {
        guard results.indices.contains(selectedIndex) else { return nil }
        return results[selectedIndex]
    }

    var isShowingRecentApps: Bool {
        query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !results.isEmpty
    }

    var preferredHeight: CGFloat {
        let searchBarHeight: CGFloat = 56
        if expandedDictionary != nil {
            return searchBarHeight + 340 + 34
        }
        guard !results.isEmpty else {
            return searchBarHeight
        }

        var contentHeight: CGFloat = 12 // top + bottom list padding
        var hasCalc = false
        var hasApps = false
        var hasDict = false

        for item in results {
            switch item {
            case .calculator:
                hasCalc = true
                contentHeight += 64
            case .app:
                if !hasApps {
                    hasApps = true
                    contentHeight += 24 // section header
                }
                contentHeight += 42
            case .dictionary:
                if !hasDict {
                    hasDict = true
                    contentHeight += 26 // section header
                }
                contentHeight += 76
            }
        }

        if hasCalc && (hasApps || hasDict) {
            contentHeight += 8
        }

        let footerHeight: CGFloat = 34
        return min(500, searchBarHeight + contentHeight + footerHeight)
    }

    // MARK: - Search

    private func scheduleSearch() {
        dictionaryTask?.cancel()

        let currentQuery = query
        let instant = searchEngine.instantResults(query: currentQuery, apps: apps, usage: usage)
        results = instant
        clampSelection()
        onPreferredHeightChange?(preferredHeight)

        let trimmed = currentQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let dictQuery = DictionaryLookup.parseQuery(trimmed) else { return }

        // Avoid dictionary lookups for valid math expressions unless explicitly prefixed
        if !dictQuery.isExplicitPrefix && MathEvaluator.evaluate(trimmed) != nil {
            return
        }

        let provider = dictionaryProvider
        dictionaryTask = Task.detached(priority: .userInitiated) { [weak self] in
            // Subtle debounce so fast typing stays effortless
            try? await Task.sleep(nanoseconds: 45_000_000)
            guard !Task.isCancelled else { return }

            let entry = provider.lookup(dictQuery.term)
            guard !Task.isCancelled else { return }

            await MainActor.run {
                guard let self, self.query == currentQuery else { return }
                let updated = self.searchEngine.merge(
                    instant: instant,
                    dictionaryEntry: entry,
                    promoteDictionary: dictQuery.isExplicitPrefix
                )
                self.results = updated
                self.clampSelection()
                self.onPreferredHeightChange?(self.preferredHeight)
            }
        }
    }

    private func clampSelection() {
        if results.isEmpty {
            selectedIndex = 0
        } else if selectedIndex >= results.count {
            selectedIndex = 0
        } else if selectedIndex < 0 {
            selectedIndex = 0
        }
    }

    // MARK: - Navigation & Actions

    func moveSelection(delta: Int) {
        guard expandedDictionary == nil, !results.isEmpty else { return }
        let count = results.count
        selectedIndex = (selectedIndex + delta % count + count) % count
    }

    func activateSelected(alternate: Bool = false) {
        if let expanded = expandedDictionary {
            if alternate {
                openInDictionaryApp(expanded.word)
            } else {
                copyToClipboard(expanded.fullDefinition, label: "Copied definition")
            }
            return
        }

        guard let item = selectedResult else { return }
        activate(item, alternate: alternate)
    }

    func activateQuickIndex(_ oneBasedIndex: Int) {
        guard expandedDictionary == nil else { return }
        let idx = oneBasedIndex - 1
        guard results.indices.contains(idx) else { return }
        selectedIndex = idx
        activate(results[idx], alternate: false)
    }

    func activate(_ item: SearchResult, alternate: Bool = false) {
        switch item {
        case .calculator(let math):
            let text = alternate ? math.formattedValue : math.rawValue
            copyToClipboard(text, label: "Copied \(text)", dismissAfter: true)

        case .app(let app, _):
            if alternate {
                NSWorkspace.shared.activateFileViewerSelecting([app.url])
                onRequestHide?()
            } else {
                usage = usageStore.recordLaunch(for: app.path)
                let config = NSWorkspace.OpenConfiguration()
                config.activates = true
                NSWorkspace.shared.openApplication(at: app.url, configuration: config) { _, _ in }
                onRequestHide?()
            }

        case .dictionary(let entry):
            if alternate {
                openInDictionaryApp(entry.word)
            } else {
                expandedDictionary = entry
                onPreferredHeightChange?(preferredHeight)
            }
        }
    }

    func copySelected() {
        if let expanded = expandedDictionary {
            copyToClipboard("\(expanded.word): \(expanded.fullDefinition)", label: "Copied definition")
            return
        }

        guard let item = selectedResult else { return }
        switch item {
        case .calculator(let math):
            copyToClipboard(math.rawValue, label: "Copied \(math.rawValue)")
        case .dictionary(let entry):
            copyToClipboard("\(entry.word): \(entry.fullDefinition)", label: "Copied definition")
        case .app(let app, _):
            copyToClipboard(app.path, label: "Copied path")
        }
    }

    func handleEscape() {
        if expandedDictionary != nil {
            expandedDictionary = nil
            onPreferredHeightChange?(preferredHeight)
        } else {
            onRequestHide?()
        }
    }

    private func openInDictionaryApp(_ word: String) {
        guard let encoded = word.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
              let url = URL(string: "dict://\(encoded)") else {
            return
        }
        NSWorkspace.shared.open(url)
        onRequestHide?()
    }

    private func copyToClipboard(_ text: String, label: String, dismissAfter: Bool = false) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)

        toastTask?.cancel()
        toastMessage = label
        toastTask = Task { [weak self] in
            if dismissAfter {
                try? await Task.sleep(nanoseconds: 320_000_000)
                guard !Task.isCancelled else { return }
                self?.onRequestHide?()
            } else {
                try? await Task.sleep(nanoseconds: 1_200_000_000)
                guard !Task.isCancelled else { return }
                self?.toastMessage = nil
            }
        }
    }

    private func startWatchingAppDirectories() {
        let watched = [
            URL(fileURLWithPath: "/Applications", isDirectory: true),
            FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications", isDirectory: true)
        ]
        directoryWatcher = DirectoryWatcher(directories: watched) { [weak self] in
            Task { @MainActor in
                self?.reindexApps()
            }
        }
    }
}
