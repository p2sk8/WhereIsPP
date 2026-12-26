import AppKit
import Foundation
import Observation
import WhereIsPPCore

@MainActor
@Observable
final class LauncherViewModel {
    var query: String = "" {
        didSet {
            if oldValue != query && isInClipMode {
                clipIndex = 0
                clipClearArmed = false
            } else if oldValue != query && !isInAIMode && !isInVocabMode {
                expandedDictionary = nil
                scheduleSearch()
            }
        }
    }

    var results: [SearchResult] = []
    private var selection = SelectionState()
    var selectedIndex: Int { selection.index }
    var expandedDictionary: DictionaryEntry?
    var toastMessage: String?
    var isIndexing: Bool = false
    var indexedAppCount: Int = 0
    var agentUsage: [AgentUsageLimit] = []

    // AI / Chat state
    var isInAIMode: Bool = false
    var aiMessages: [AIMessage] = []
    var isStreamingAI: Bool = false
    var aiError: String? { didSet { if aiError == nil { aiRetry = nil } } }
    /// Set when macOS refused the keychain, so the user can choose to be asked again.
    var aiRetry: (() -> Void)?

    // In My Life Vocabulary state
    var isInVocabMode: Bool = false
    var vocabLoading: Bool = false
    var vocabError: String? { didSet { if vocabError == nil { vocabRetry = nil } } }
    var vocabRetry: (() -> Void)?
    var vocabWords: [VocabWord] = []
    var vocabReviewStatus: VocabReviewStatus?
    var vocabLastQuery: String = ""

    // Clipboard history and screenshots state
    var clipTab: ClipTab?
    var clipIndex = 0
    /// True after the first "Clear all", which asks before deleting.
    var clipClearArmed = false
    /// nil while the folder is being read.
    var screenshots: ScreenshotFinder.Result?
    /// Newest screenshot shown on the empty-search home page (loaded in the background).
    var latestScreenshot: ScreenshotItem?

    // Mascot state
    var currentMascotPlacement: MascotPlacement = MascotPlacement.randomNext(excluding: nil)
    var currentMascotSpace: MascotSpace = .standard
    var isPanelVisible: Bool = false

    var currentMascotPose: MascotPose {
        currentMascotPlacement.pose
    }

    var effectiveMascotPlacement: MascotPlacement {
        MascotPlacement.effectivePlacement(
            for: currentMascotPlacement,
            isStreamingAI: isStreamingAI,
            in: currentMascotSpace
        )
    }

    let aiSettings: AISettings
    let themeStore: ThemeStore
    let inMyLifeStore: InMyLifeStore
    let clipboard: ClipboardMonitor
    @ObservationIgnored let screenshotFinder: () -> ScreenshotFinder
    @ObservationIgnored var screenshotTask: Task<Void, Never>?
    @ObservationIgnored var latestScreenshotTask: Task<Void, Never>?

    @ObservationIgnored var onRequestHide: (() -> Void)?
    @ObservationIgnored var onPreferredHeightChange: ((CGFloat) -> Void)?
    @ObservationIgnored var onOpenSettings: ((SettingsTab) -> Void)?

    @ObservationIgnored private let indexer = AppIndexer()
    @ObservationIgnored private let fileIndexer = ShallowFileIndexer()
    @ObservationIgnored private let spotlightSearcher = SpotlightFileSearcher()
    @ObservationIgnored private let usageStore = UsageStore()
    @ObservationIgnored private let recentSearchStore = RecentSearchStore()
    @ObservationIgnored private let agentUsageReader = AgentUsageReader()
    @ObservationIgnored private let searchEngine = SearchEngine(maxAppResults: 8, maxSettingsResults: 4, maxFileResults: 6, maxRecentApps: 8, maxMostUsed: 4)
    @ObservationIgnored private let dictionaryProvider = SystemDictionaryProvider()
    @ObservationIgnored private let aiClient = AIClient()
    @ObservationIgnored private let inMyLifeClient = InMyLifeMCPClient()

    @ObservationIgnored private var apps: [AppItem] = []
    @ObservationIgnored private var shallowFiles: [FileItem] = []
    @ObservationIgnored private var usage: [String: AppUsageRecord] = [:]
    @ObservationIgnored private var recentSearches: [RecentSearchItem] = []
    @ObservationIgnored private var dictionaryTask: Task<Void, Never>?
    @ObservationIgnored private var fileSearchTask: Task<Void, Never>?
    @ObservationIgnored private var aiTask: Task<Void, Never>?
    @ObservationIgnored private var vocabTask: Task<Void, Never>?
    @ObservationIgnored private var toastTask: Task<Void, Never>?
    @ObservationIgnored private var directoryWatcher: DirectoryWatcher?
    @ObservationIgnored private var lastHiddenAt: Date?
    /// The query text that `results` belongs to. `nil` forces the next search to select the first row.
    @ObservationIgnored private var resultsQuery: String?

    init(
        aiSettings: AISettings = AISettings(),
        themeStore: ThemeStore = ThemeStore(),
        inMyLifeStore: InMyLifeStore = InMyLifeStore(),
        clipboard: ClipboardMonitor = ClipboardMonitor(),
        screenshotFinder: @escaping () -> ScreenshotFinder = { ScreenshotFinder() }
    ) {
        self.aiSettings = aiSettings
        self.themeStore = themeStore
        self.inMyLifeStore = inMyLifeStore
        self.clipboard = clipboard
        self.screenshotFinder = screenshotFinder
        usage = usageStore.loadAll()
        recentSearches = recentSearchStore.loadAll()
        reindexApps()
        reindexShallowFiles()
        startWatchingAppDirectories()
    }

    func reindexShallowFiles() {
        let fileIndexer = self.fileIndexer
        Task.detached(priority: .utility) {
            let scanned = fileIndexer.scan()
            await MainActor.run { [weak self] in
                guard let self else { return }
                self.shallowFiles = scanned
                if !self.isInAIMode && !self.isInClipMode && !self.query.isEmpty {
                    self.scheduleSearch()
                }
            }
        }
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
                if !self.isInAIMode && !self.isInClipMode {
                    self.scheduleSearch()
                }
            }
        }
    }

    func prepareForDisplay(
        now: Date = Date(),
        keepSession: Bool = false,
        mascotSpace: MascotSpace = .standard
    ) {
        toastMessage = nil
        currentMascotSpace = mascotSpace
        currentMascotPlacement = MascotPlacement.randomNext(excluding: currentMascotPlacement, in: mascotSpace)
        isPanelVisible = true
        agentUsage = agentUsageReader.load()
        reindexShallowFiles()
        refreshLatestScreenshot()
        clipboard.checkNow()

        let shouldReset = !keepSession && SessionResetPolicy.shouldReset(
            lastHiddenAt: lastHiddenAt,
            now: now,
            timeout: themeStore.sessionResetTimeout
        )

        if shouldReset {
            aiTask?.cancel()
            vocabTask?.cancel()
            fileSearchTask?.cancel()
            dictionaryTask?.cancel()
            isStreamingAI = false
            isInAIMode = false
            isInVocabMode = false
            leaveClipMode()
            vocabLoading = false
            vocabError = nil
            aiError = nil
            expandedDictionary = nil
            resultsQuery = nil
            query = ""
            scheduleSearch()
        } else {
            // Preserve active search, dictionary detail, /vocab, /usage, or /ai view
            if !isInAIMode && !isInVocabMode && !isInClipMode && expandedDictionary == nil {
                scheduleSearch()
            } else {
                refreshClipMode()
                onPreferredHeightChange?(preferredHeight)
            }
        }
    }

    func markHidden(now: Date = Date()) {
        if isPanelVisible {
            lastHiddenAt = now
        }
        isPanelVisible = false
        ThumbnailCache.shared.clear()
    }

    var selectedResult: SearchResult? {
        guard results.indices.contains(selectedIndex) else { return nil }
        return results[selectedIndex]
    }

    var agentUsageSummary: [AgentUsageSummaryItem] {
        AgentUsageReader.summary(agentUsage)
    }

    /// How many of the first rows on the empty search page belong to "Most used", "Recent", and "Recent screenshot".
    private(set) var mostUsedCount = 0
    private(set) var recentCount = 0
    private(set) var hasHomeScreenshot = false

    func isHomeSectionStart(_ index: Int) -> Bool {
        if index == 0 { return true }
        if mostUsedCount > 0 && recentCount > 0 && index == mostUsedCount { return true }
        if hasHomeScreenshot && index == mostUsedCount + recentCount { return true }
        return false
    }

    var isShowingRecentApps: Bool {
        query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !results.isEmpty
    }

    var activeAIProviderName: String {
        aiSettings.selectedProvider.displayName
    }

    var preferredCardHeight: CGFloat {
        let searchBarHeight: CGFloat = 56
        if isInAIMode || isInVocabMode || isInClipMode {
            return searchBarHeight + 370 + 34
        }
        if expandedDictionary != nil {
            return searchBarHeight + 340 + 34
        }
        guard !results.isEmpty else {
            // Leave comfortable room for side-clinging poses even on an empty query
            if themeStore.showMascot && effectiveMascotPlacement.position.isSide {
                return effectiveMascotPlacement.pose == .peekingEdge ? 136 : 104
            }
            return searchBarHeight
        }

        var contentHeight: CGFloat = 12
        var hasCommands = false
        var hasThemes = false
        var hasAgentUsage = false
        var hasRecent = false
        var hasCalc = false
        var hasApps = false
        var hasSettings = false
        var hasFiles = false
        var hasDict = false

        let unifiedRecent = isShowingRecentApps

        for (index, item) in results.enumerated() {
            if unifiedRecent {
                if isHomeSectionStart(index) {
                    contentHeight += 24
                }
                switch item {
                case .app: contentHeight += 42
                case .setting: contentHeight += 46
                case .file: contentHeight += 44
                case .recentSearch: contentHeight += 44
                case .screenshot: contentHeight += 44
                default: contentHeight += 44
                }
                continue
            }

            switch item {
            case .command:
                if !hasCommands {
                    hasCommands = true
                    contentHeight += 24
                }
                contentHeight += 48
            case .themeOption:
                if !hasThemes {
                    hasThemes = true
                    contentHeight += 24
                }
                contentHeight += 50
            case .agentUsage:
                if !hasAgentUsage {
                    hasAgentUsage = true
                    contentHeight += 24
                }
                contentHeight += 50
            case .recentSearch:
                if !hasRecent {
                    hasRecent = true
                    contentHeight += 24
                }
                contentHeight += 44
            case .calculator:
                hasCalc = true
                contentHeight += 64
            case .app:
                if !hasApps {
                    hasApps = true
                    contentHeight += 24
                }
                contentHeight += 42
            case .setting:
                if !hasSettings {
                    hasSettings = true
                    contentHeight += 24
                }
                contentHeight += 46
            case .file:
                if !hasFiles {
                    hasFiles = true
                    contentHeight += 24
                }
                contentHeight += 44
            case .screenshot:
                contentHeight += 68
            case .dictionary:
                if !hasDict {
                    hasDict = true
                    contentHeight += 26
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

    var bottomInset: CGFloat {
        if themeStore.showMascot && effectiveMascotPlacement.position.isBottom {
            return LauncherPanel.bottomMascotInset
        }
        return LauncherPanel.bottomShadowInset
    }

    var preferredHeight: CGFloat {
        LauncherPanel.topMascotInset + preferredCardHeight + bottomInset
    }

    // MARK: - Search

    func cancelSearchTasks() {
        dictionaryTask?.cancel()
        fileSearchTask?.cancel()
    }

    func restartSearch() {
        scheduleSearch()
    }

    private func scheduleSearch() {
        cancelSearchTasks()

        let currentQuery = query
        if currentQuery.lowercased().contains("/usage") {
            agentUsage = agentUsageReader.load()
        }
        if currentQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let home = searchEngine.homeSections(
                apps: apps,
                files: shallowFiles,
                usage: usage,
                recentSearches: recentSearches,
                latestScreenshot: latestScreenshot
            )
            let queryChanged = resultsQuery != currentQuery
            resultsQuery = currentQuery
            mostUsedCount = home.mostUsed.count
            recentCount = home.recent.count
            hasHomeScreenshot = home.screenshot != nil
            showResults(home.all, queryChanged: queryChanged)
            return
        }
        let instant = searchEngine.instantResults(
            query: currentQuery,
            apps: apps,
            usage: usage,
            agentUsage: agentUsage,
            files: shallowFiles,
            recentSearches: recentSearches
        )
        let queryChanged = resultsQuery != currentQuery
        resultsQuery = currentQuery

        let trimmed = currentQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.hasPrefix("/") else {
            showResults(instant, queryChanged: queryChanged)
            return
        }

        let isMath = MathEvaluator.evaluate(trimmed) != nil
        let dictQuery = DictionaryLookup.parseQuery(trimmed)
        if queryChanged {
            showResults(instant, queryChanged: true)
        } else {
            let refreshed = searchEngine.keepingLateRows(
                from: results,
                in: instant,
                promoteDictionary: dictQuery?.isExplicitPrefix == true
            )
            showResults(refreshed, queryChanged: false)
        }

        // 1. Live Spotlight file & folder lookup (for queries >= 2 chars, non-math, non-explicit dict)
        if trimmed.count >= 2 && !isMath && dictQuery?.isExplicitPrefix != true {
            let searcher = spotlightSearcher
            let shallowSnapshot = shallowFiles
            let usageSnapshot = usage
            let engine = searchEngine

            fileSearchTask = Task.detached(priority: .userInitiated) { [weak self] in
                try? await Task.sleep(nanoseconds: 75_000_000)
                guard !Task.isCancelled else { return }

                let spotlightHits = searcher.search(query: trimmed, limit: 400)
                guard !Task.isCancelled else { return }

                let combined = shallowSnapshot + spotlightHits
                let rankedFiles = engine.rankFiles(
                    query: trimmed,
                    candidates: combined,
                    usage: usageSnapshot
                )
                guard !Task.isCancelled else { return }

                await MainActor.run {
                    guard let self, !self.isInAIMode, !self.isInClipMode, self.query == currentQuery else { return }
                    let updated = self.searchEngine.merge(
                        instant: self.results,
                        fileResults: rankedFiles,
                        dictionaryEntry: nil,
                        promoteDictionary: false
                    )
                    self.showResults(updated, queryChanged: false)
                }
            }
        }

        // 2. Offline macOS dictionary lookup
        guard let dictQuery else { return }
        if !dictQuery.isExplicitPrefix && isMath {
            return
        }

        let provider = dictionaryProvider
        dictionaryTask = Task.detached(priority: .userInitiated) { [weak self] in
            try? await Task.sleep(nanoseconds: 45_000_000)
            guard !Task.isCancelled else { return }

            let entry = provider.lookup(dictQuery.term)
            guard !Task.isCancelled else { return }

            await MainActor.run {
                guard let self, !self.isInAIMode, !self.isInClipMode, self.query == currentQuery else { return }
                let updated = self.searchEngine.merge(
                    instant: self.results,
                    fileResults: nil,
                    dictionaryEntry: entry,
                    promoteDictionary: dictQuery.isExplicitPrefix
                )
                self.showResults(updated, queryChanged: false)
            }
        }
    }

    private func showResults(_ newResults: [SearchResult], queryChanged: Bool) {
        let updated = selection.afterUpdate(
            selectedID: selectedResult?.id,
            newIDs: newResults.map(\.id),
            queryChanged: queryChanged
        )
        results = newResults
        selection = updated
        onPreferredHeightChange?(preferredHeight)
    }

    // MARK: - Navigation & Actions

    func selectRow(_ index: Int) {
        selection = SelectionState(index: index, isUserChosen: true)
    }

    func moveSelection(delta: Int) {
        if clipTab == .screenshots {
            moveScreenshotRow(delta)
            return
        }
        if isInClipMode {
            moveClipSelection(delta)
            return
        }
        guard !isInAIMode, !isInVocabMode, expandedDictionary == nil, !results.isEmpty else { return }
        let count = results.count
        selectRow((selectedIndex + delta % count + count) % count)
    }

    func handleTab() -> Bool {
        if isInClipMode {
            toggleClipTab()
            return true
        }
        guard !isInAIMode, !isInVocabMode, case .command(let action) = selectedResult else { return false }
        if action.isAutocompleteOnly || action.definition.expectsArgument {
            query = action.definition.trigger + " "
            return true
        }
        return false
    }

    func activateSelected(alternate: Bool = false) {
        if isInClipMode {
            activateClipSelection(alternate: alternate)
            return
        }

        if isInVocabMode {
            let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                query = ""
                runVocabLookup(trimmed)
            } else if let firstWord = vocabWords.first {
                copyToClipboard(formatVocabCopy(firstWord), label: "Copied \(firstWord.word)")
            }
            return
        }

        if isInAIMode {
            let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                query = ""
                sendAIMessage(trimmed)
            } else if let lastAssistant = aiMessages.last(where: { $0.role == .assistant && !$0.content.isEmpty }) {
                copyToClipboard(lastAssistant.content, label: "Copied reply")
            }
            return
        }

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
        if isInClipMode {
            activateClipSelection(at: oneBasedIndex - 1)
            return
        }
        guard !isInAIMode, !isInVocabMode, expandedDictionary == nil else { return }
        let idx = oneBasedIndex - 1
        guard results.indices.contains(idx) else { return }
        selectRow(idx)
        activate(results[idx], alternate: false)
    }

    func activate(_ item: SearchResult, alternate: Bool = false) {
        switch item {
        case .command(let action):
            handleCommand(action)

        case .themeOption(let theme):
            selectTheme(theme)

        case .agentUsage(let limit):
            if limit.limitName == nil {
                openUsageCompanionApp()
            } else {
                copyToClipboard(limit.copyText(), label: "Copied usage")
            }

        case .recentSearch(let recent):
            activateRecentSearch(recent)

        case .calculator(let math):
            recentSearches = recentSearchStore.record(
                query: math.expression,
                subtitle: "Calculator · \(math.formattedValue)",
                symbolName: "equal.circle.fill"
            )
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

        case .setting(let pane, _):
            usage = usageStore.recordLaunch(for: pane.urlString)
            if let url = pane.url {
                NSWorkspace.shared.open(url)
            }
            onRequestHide?()

        case .file(let item, _):
            if alternate {
                NSWorkspace.shared.activateFileViewerSelecting([item.url])
                onRequestHide?()
            } else {
                usage = usageStore.recordLaunch(for: item.path)
                NSWorkspace.shared.open(item.url)
                onRequestHide?()
            }

        case .screenshot(let shot):
            if alternate {
                showInFinder(shot)
            } else {
                copyScreenshot(shot, dismiss: true)
            }

        case .dictionary(let entry):
            recentSearches = recentSearchStore.record(
                query: entry.word,
                subtitle: "Dictionary",
                symbolName: "book.closed.fill"
            )
            if alternate {
                openInDictionaryApp(entry.word)
            } else {
                expandedDictionary = entry
                onPreferredHeightChange?(preferredHeight)
            }
        }
    }

    private func activateRecentSearch(_ item: RecentSearchItem) {
        let trimmed = item.query.trimmingCharacters(in: .whitespacesAndNewlines)
        let lower = trimmed.lowercased()

        if lower == "/vocab" {
            enterVocabMode(initialQuery: "")
        } else if lower.hasPrefix("/vocab ") {
            let arg = String(trimmed.dropFirst(7)).trimmingCharacters(in: .whitespacesAndNewlines)
            enterVocabMode(initialQuery: arg)
        } else if lower.hasPrefix("/ai ") {
            let prompt = String(trimmed.dropFirst(4)).trimmingCharacters(in: .whitespacesAndNewlines)
            enterAIMode(resetHistory: true, initialPrompt: prompt)
        } else {
            query = trimmed
        }
    }

    private func handleCommand(_ action: SlashCommandAction) {
        switch action.definition.kind {
        case .ai:
            if action.argument.isEmpty {
                query = "/ai "
                return
            }
            recentSearches = recentSearchStore.record(
                query: "/ai \(action.argument)",
                subtitle: "AI · \(activeAIProviderName)",
                symbolName: "sparkles"
            )
            enterAIMode(resetHistory: true, initialPrompt: action.argument)

        case .chat:
            if action.isAutocompleteOnly && query.trimmingCharacters(in: .whitespacesAndNewlines) != "/chat" {
                query = "/chat "
                return
            }
            enterAIMode(
                resetHistory: false,
                initialPrompt: action.argument.isEmpty ? nil : action.argument
            )

        case .vocab:
            if action.isAutocompleteOnly && query.trimmingCharacters(in: .whitespacesAndNewlines) != "/vocab" {
                query = "/vocab "
                return
            }
            enterVocabMode(initialQuery: action.argument)

        case .learn:
            guard let parsed = LearnWordInput.parse(action.argument) else {
                query = "/learn "
                return
            }
            enterVocabMode(initialQuery: nil)
            saveWordToInMyLife(word: parsed.word, status: .learning, explicitMeaning: parsed.meaning)

        case .theme:
            query = "/theme "

        case .usage:
            query = "/usage"

        case .clip:
            enterClipMode(.history, search: action.argument)

        case .shots:
            enterClipMode(.screenshots, search: action.argument)

        case .settings:
            onRequestHide?()
            onOpenSettings?(.ai)
        }
    }

    func selectTheme(_ theme: AppTheme) {
        themeStore.selectedTheme = theme
        toastMessage = "Theme: \(theme.displayName)"
        scheduleToastClear()
    }

    // MARK: - AI Mode

    func enterAIMode(resetHistory: Bool, initialPrompt: String?) {
        dictionaryTask?.cancel()
        aiTask?.cancel()
        isStreamingAI = false
        aiError = nil

        if resetHistory {
            aiMessages = []
        }

        isInAIMode = true
        query = ""
        onPreferredHeightChange?(preferredHeight)

        if let prompt = initialPrompt, !prompt.isEmpty {
            sendAIMessage(prompt)
        } else if aiSettings.hasAPIKey(for: aiSettings.selectedProvider) == false {
            aiError = AIClientError.missingAPIKey(aiSettings.selectedProvider).localizedDescription
        }
    }

    func sendAIMessage(_ prompt: String) {
        let trimmed = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        aiTask?.cancel()
        aiError = nil

        let provider = aiSettings.selectedProvider
        let model = aiSettings.model(for: provider)

        let question = AIMessage(role: .user, content: trimmed)
        aiMessages.append(question)
        let historyToSend = aiMessages
        let assistantId = UUID()
        aiMessages.append(AIMessage(id: assistantId, role: .assistant, content: ""))
        isStreamingAI = true

        let client = aiClient
        let aiSettings = self.aiSettings
        aiTask = Task { [weak self] in
            let apiKey: String
            do {
                guard let key = try await aiSettings.apiKey(for: provider) else {
                    throw AIClientError.missingAPIKey(provider)
                }
                apiKey = key
            } catch {
                guard !Task.isCancelled, let self else { return }
                self.isStreamingAI = false
                self.aiMessages.removeAll { $0.id == assistantId || $0.id == question.id }
                self.aiError = error.localizedDescription
                if error as? SecretError == .notAllowed {
                    self.aiRetry = { [weak self] in
                        aiSettings.allowAskingAgain(for: provider)
                        self?.sendAIMessage(trimmed)
                    }
                }
                return
            }
            guard !Task.isCancelled else { return }
            do {
                let stream = client.streamResponse(
                    provider: provider,
                    model: model,
                    apiKey: apiKey,
                    messages: historyToSend
                )
                for try await chunk in stream {
                    guard !Task.isCancelled, let self else { break }
                    if let idx = self.aiMessages.firstIndex(where: { $0.id == assistantId }) {
                        self.aiMessages[idx].content += chunk
                    }
                }
                await MainActor.run { [weak self] in
                    self?.isStreamingAI = false
                }
            } catch {
                if Task.isCancelled { return }
                await MainActor.run { [weak self] in
                    guard let self else { return }
                    self.isStreamingAI = false
                    if let idx = self.aiMessages.firstIndex(where: { $0.id == assistantId }),
                       self.aiMessages[idx].content.isEmpty {
                        self.aiMessages.remove(at: idx)
                    }
                    self.aiError = error.localizedDescription
                }
            }
        }
    }

    func stopStreamingAI() {
        aiTask?.cancel()
        isStreamingAI = false
    }

    func clearAIChat() {
        aiTask?.cancel()
        isStreamingAI = false
        aiMessages = []
        aiError = nil
        toastMessage = "Cleared chat"
        scheduleToastClear()
    }

    func exitAIMode() {
        aiTask?.cancel()
        isStreamingAI = false
        isInAIMode = false
        aiError = nil
        query = ""
        scheduleSearch()
    }

    func openAISettingsFromPanel() {
        onRequestHide?()
        onOpenSettings?(.ai)
    }

    func openInMyLifeSettingsFromPanel() {
        onRequestHide?()
        onOpenSettings?(.inMyLife)
    }

    // MARK: - In My Life Vocabulary Mode

    func enterVocabMode(initialQuery: String?) {
        dictionaryTask?.cancel()
        fileSearchTask?.cancel()
        vocabTask?.cancel()

        isInVocabMode = true
        vocabError = nil
        query = ""
        onPreferredHeightChange?(preferredHeight)

        if let initialQuery {
            runVocabLookup(initialQuery)
        }
    }

    func exitVocabMode() {
        vocabTask?.cancel()
        vocabLoading = false
        isInVocabMode = false
        vocabError = nil
        query = ""
        scheduleSearch()
    }

    func runVocabLookup(_ rawSearch: String) {
        vocabTask?.cancel()
        vocabError = nil
        vocabLoading = true

        let trimmed = rawSearch.trimmingCharacters(in: .whitespacesAndNewlines)
        vocabLastQuery = trimmed
        if !trimmed.isEmpty {
            recentSearches = recentSearchStore.record(
                query: "/vocab \(trimmed)",
                subtitle: "In My Life · Vocabulary",
                symbolName: "character.book.closed.fill"
            )
        }

        let client = inMyLifeClient
        vocabTask = Task { [weak self] in
            guard let self else { return }
            do {
                let (endpoint, token) = try await self.inMyLifeStore.validCredentials()
                if trimmed.isEmpty {
                    let status = try await client.reviewStatus(endpoint: endpoint, accessToken: token)
                    guard !Task.isCancelled else { return }
                    self.vocabReviewStatus = status
                    self.vocabWords = []
                    self.vocabLoading = false
                } else {
                    let response = try await client.findWords(endpoint: endpoint, accessToken: token, search: trimmed, limit: 12)
                    guard !Task.isCancelled else { return }
                    self.vocabWords = response.words
                    self.vocabReviewStatus = nil
                    self.vocabLoading = false
                }
            } catch {
                if Task.isCancelled { return }
                self.vocabLoading = false
                self.vocabError = error.localizedDescription
                self.offerVocabRetry(after: error) { $0.runVocabLookup(trimmed) }
            }
        }
    }

    func saveWordToInMyLife(word: String, status: VocabStatus, explicitMeaning: String? = nil) {
        let cleaned = word.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }

        vocabTask?.cancel()
        vocabError = nil
        vocabLoading = true

        let client = inMyLifeClient
        vocabTask = Task { [weak self] in
            guard let self else { return }
            do {
                let (endpoint, token) = try await self.inMyLifeStore.validCredentials()
                do {
                    _ = try await client.markWord(
                        endpoint: endpoint,
                        accessToken: token,
                        word: cleaned,
                        status: status,
                        meaning: explicitMeaning
                    )
                } catch InMyLifeError.toolError(let msg) where explicitMeaning == nil && msg.lowercased().contains("not in the word lists") {
                    // Fallback to macOS offline dictionary summary when word isn't in built-in lists
                    let dictSummary = DictionaryLookup.lookupSystemDictionary(cleaned)?.summary
                    guard let fallbackMeaning = dictSummary, !fallbackMeaning.isEmpty else {
                        throw InMyLifeError.toolError(msg)
                    }
                    _ = try await client.markWord(
                        endpoint: endpoint,
                        accessToken: token,
                        word: cleaned,
                        status: status,
                        meaning: fallbackMeaning
                    )
                }

                guard !Task.isCancelled else { return }
                self.toastMessage = "Saved \"\(cleaned)\" → \(status.displayName)"
                self.scheduleToastClear()

                // Refresh word info so user immediately sees updated status, Thai meaning, and progress
                if self.isInVocabMode {
                    let found = try? await client.findWords(endpoint: endpoint, accessToken: token, search: cleaned, limit: 8)
                    if let found, !Task.isCancelled {
                        self.vocabWords = found.words
                        self.vocabReviewStatus = nil
                    }
                }
                self.vocabLoading = false
            } catch {
                if Task.isCancelled { return }
                self.vocabLoading = false
                if self.isInVocabMode {
                    self.vocabError = error.localizedDescription
                    self.offerVocabRetry(after: error) {
                        $0.saveWordToInMyLife(word: cleaned, status: status, explicitMeaning: explicitMeaning)
                    }
                } else if error as? SecretError == .notAllowed {
                    // A short message has no room for "Try again", so show the vocabulary view.
                    self.enterVocabMode(initialQuery: nil)
                    self.vocabError = error.localizedDescription
                    self.offerVocabRetry(after: error) {
                        $0.saveWordToInMyLife(word: cleaned, status: status, explicitMeaning: explicitMeaning)
                    }
                } else {
                    self.toastMessage = error.localizedDescription
                    self.scheduleToastClear()
                }
            }
        }
    }

    private func offerVocabRetry(after error: Error, _ action: @escaping (LauncherViewModel) -> Void) {
        guard error as? SecretError == .notAllowed else { return }
        vocabRetry = { [weak self] in
            guard let self else { return }
            self.inMyLifeStore.allowAskingAgain()
            action(self)
        }
    }

    func saveSelectedDictionaryToLearning() -> Bool {
        let targetEntry: DictionaryEntry?
        if let expanded = expandedDictionary {
            targetEntry = expanded
        } else if case .dictionary(let entry) = selectedResult {
            targetEntry = entry
        } else {
            targetEntry = nil
        }

        guard let entry = targetEntry else { return false }
        if inMyLifeStore.isConnected == false {
            toastMessage = "Connect In My Life in /settings first"
            scheduleToastClear()
            return true
        }
        saveWordToInMyLife(word: entry.word, status: .learning, explicitMeaning: entry.summary)
        return true
    }

    func copyVocabWord(_ word: VocabWord) {
        copyToClipboard(formatVocabCopy(word), label: "Copied \(word.word)")
    }

    private func formatVocabCopy(_ word: VocabWord) -> String {
        var parts = ["\(word.word) [\(word.status.displayName)]"]
        if !word.meaning.isEmpty { parts.append(word.meaning) }
        if let thai = word.thai, !thai.isEmpty { parts.append("TH: \(thai)") }
        if let note = word.note, !note.isEmpty { parts.append("Note: \(note)") }
        return parts.joined(separator: " — ")
    }

    // MARK: - Copy & Escape

    func copySelected() {
        if isInClipMode {
            activateClipSelection(dismiss: false)
            return
        }

        if isInVocabMode {
            if let first = vocabWords.first {
                copyVocabWord(first)
            }
            return
        }

        if isInAIMode {
            if let lastAssistant = aiMessages.last(where: { $0.role == .assistant && !$0.content.isEmpty }) {
                copyToClipboard(lastAssistant.content, label: "Copied reply")
            }
            return
        }

        if let expanded = expandedDictionary {
            copyToClipboard("\(expanded.word): \(expanded.fullDefinition)", label: "Copied definition")
            return
        }

        guard let item = selectedResult else { return }
        switch item {
        case .command(let action):
            copyToClipboard(action.definition.trigger, label: "Copied command")
        case .themeOption(let theme):
            copyToClipboard(theme.displayName, label: "Copied theme name")
        case .agentUsage(let limit):
            copyToClipboard(limit.copyText(), label: "Copied usage")
        case .recentSearch(let recent):
            copyToClipboard(recent.query, label: "Copied query")
        case .calculator(let math):
            copyToClipboard(math.rawValue, label: "Copied \(math.rawValue)")
        case .dictionary(let entry):
            copyToClipboard("\(entry.word): \(entry.fullDefinition)", label: "Copied definition")
        case .app(let app, _):
            copyToClipboard(app.path, label: "Copied path")
        case .setting(let pane, _):
            copyToClipboard(pane.urlString, label: "Copied settings URL")
        case .file(let item, _):
            copyToClipboard(item.path, label: "Copied path")
        case .screenshot(let shot):
            copyScreenshot(shot, dismiss: false)
        }
    }

    func handleEscape() {
        if isInClipMode {
            exitClipMode()
        } else if isInVocabMode {
            exitVocabMode()
        } else if isInAIMode {
            if isStreamingAI {
                stopStreamingAI()
            } else {
                exitAIMode()
            }
        } else if expandedDictionary != nil {
            expandedDictionary = nil
            onPreferredHeightChange?(preferredHeight)
        } else {
            onRequestHide?()
        }
    }

    private func openUsageCompanionApp() {
        guard let url = NSWorkspace.shared.urlForApplication(
            withBundleIdentifier: AgentUsageReader.companionBundleIdentifier
        ) else {
            toastMessage = "Punpun Me Token not found"
            scheduleToastClear()
            return
        }
        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration()) { _, _ in }
        onRequestHide?()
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
        clipboard.copy(text: text)
        showToast(label, dismissAfter: dismissAfter)
    }

    func showToast(_ label: String, dismissAfter: Bool = false) {
        toastTask?.cancel()
        toastMessage = label
        if dismissAfter {
            toastTask = Task { [weak self] in
                try? await Task.sleep(nanoseconds: 320_000_000)
                guard !Task.isCancelled else { return }
                self?.onRequestHide?()
            }
        } else {
            scheduleToastClear()
        }
    }

    private func scheduleToastClear() {
        toastTask?.cancel()
        toastTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            guard !Task.isCancelled else { return }
            self?.toastMessage = nil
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
