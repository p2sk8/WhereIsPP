import Foundation
import Testing
@testable import WhereIsPPCore

struct MockDictionaryProvider: DictionaryProviding {
    let entries: [String: DictionaryEntry]

    func lookup(_ term: String) -> DictionaryEntry? {
        entries[term.lowercased()]
    }
}

@Suite("SearchEngine")
struct SearchEngineTests {
    let sampleApps: [AppItem] = [
        AppItem(name: "Safari", bundleIdentifier: "com.apple.Safari", path: "/Applications/Safari.app"),
        AppItem(name: "Terminal", bundleIdentifier: "com.apple.Terminal", path: "/System/Applications/Utilities/Terminal.app"),
        AppItem(name: "Calculator", bundleIdentifier: "com.apple.calculator", path: "/System/Applications/Calculator.app"),
        AppItem(name: "Calendar", bundleIdentifier: "com.apple.iCal", path: "/System/Applications/Calendar.app")
    ]

    let mockDict = MockDictionaryProvider(entries: [
        "terminal": DictionaryEntry(
            word: "terminal",
            phonetic: "/ˈtərmənl/",
            summary: "adjective forming or situated at the end or extremity of something.",
            fullDefinition: "adjective forming or situated at the end or extremity of something."
        ),
        "ephemeral": DictionaryEntry(
            word: "ephemeral",
            phonetic: "/əˈfem(ə)rəl/",
            summary: "adjective lasting for a very short time.",
            fullDefinition: "adjective lasting for a very short time."
        )
    ])

    @Test("Dictionary result appears below matching apps by default")
    func dictionaryBelowApps() {
        let engine = SearchEngine()
        let results = engine.search(query: "terminal", apps: sampleApps, usage: [:], dictionaryProvider: mockDict)

        #expect(results.count == 2)
        if case .app(let app, _) = results[0] {
            #expect(app.name == "Terminal")
        } else {
            Issue.record("Expected Terminal app first")
        }

        if case .dictionary(let entry) = results[1] {
            #expect(entry.word == "terminal")
        } else {
            Issue.record("Expected dictionary entry below apps")
        }
    }

    @Test("Explicit define prefix promotes dictionary result to top")
    func explicitDefinePromoted() {
        let engine = SearchEngine()
        let results = engine.search(query: "define terminal", apps: sampleApps, usage: [:], dictionaryProvider: mockDict)

        #expect(!results.isEmpty)
        if case .dictionary(let entry) = results[0] {
            #expect(entry.word == "terminal")
        } else {
            Issue.record("Expected dictionary entry first on explicit prefix")
        }
    }

    @Test("Calculator appears first for math expressions")
    func calculatorFirst() {
        let engine = SearchEngine()
        let results = engine.search(query: "12 * 12", apps: sampleApps, usage: [:], dictionaryProvider: mockDict)

        #expect(results.count == 1)
        if case .calculator(let math) = results[0] {
            #expect(math.rawValue == "144")
        } else {
            Issue.record("Expected calculator result")
        }
    }

    @Test("Empty query shows recently launched apps ordered by recency")
    func emptyQueryShowsRecentApps() {
        let now = Date()
        let usage: [String: AppUsageRecord] = [
            "/Applications/Safari.app": AppUsageRecord(launchCount: 1, lastLaunched: now.addingTimeInterval(-3600)),
            "/System/Applications/Utilities/Terminal.app": AppUsageRecord(launchCount: 1, lastLaunched: now.addingTimeInterval(-60))
        ]

        let engine = SearchEngine()
        let results = engine.search(query: "", apps: sampleApps, usage: usage, dictionaryProvider: mockDict)

        #expect(results.count == 2)
        if case .app(let first, _) = results[0] {
            #expect(first.name == "Terminal")
        } else {
            Issue.record("Expected most recent app first")
        }
    }

    @Test("Empty query mixes recent apps, settings, files, and searches newest first")
    func emptyQueryShowsUnifiedRecentActivity() {
        let now = Date()
        let file = FileItem(name: "in-my-life", path: "/Users/tester/github/in-my-life", isDirectory: true)
        let usage: [String: AppUsageRecord] = [
            "/Applications/Safari.app": AppUsageRecord(launchCount: 1, lastLaunched: now.addingTimeInterval(-300)),
            "x-apple.systempreferences:com.apple.Displays-Settings.extension": AppUsageRecord(launchCount: 1, lastLaunched: now.addingTimeInterval(-120)),
            file.path: AppUsageRecord(launchCount: 1, lastLaunched: now.addingTimeInterval(-60))
        ]
        let recentSearches = [
            RecentSearchItem(query: "/vocab abandon", subtitle: "In My Life · Vocabulary", timestamp: now.addingTimeInterval(-10))
        ]

        let engine = SearchEngine()
        let results = engine.instantResults(
            query: "",
            apps: sampleApps,
            usage: usage,
            files: [file],
            recentSearches: recentSearches
        )

        #expect(results.count == 4)
        if case .recentSearch(let r) = results[0] { #expect(r.query == "/vocab abandon") } else { Issue.record("Expected recent search first") }
        if case .file(let f, _) = results[1] { #expect(f.name == "in-my-life") } else { Issue.record("Expected recent file second") }
        if case .setting(let s, _) = results[2] { #expect(s.id == "displays") } else { Issue.record("Expected recent setting third") }
        if case .app(let a, _) = results[3] { #expect(a.name == "Safari") } else { Issue.record("Expected recent app fourth") }
    }

    @Test("Most used app comes first among equally good matches, then last opened")
    func mostUsedAppWinsWithinMatchTier() {
        let now = Date()
        let weather = AppItem(name: "Weather", path: "/System/Applications/Weather.app")
        let wezterm = AppItem(name: "WezTerm", path: "/Applications/WezTerm.app")
        let browser = AppItem(name: "Brave Web", path: "/Applications/Brave Web.app")

        func names(_ query: String, weatherOpens: Int, weztermOpens: Int) -> [String] {
            let usage: [String: AppUsageRecord] = [
                weather.path: AppUsageRecord(launchCount: weatherOpens, lastLaunched: now.addingTimeInterval(-60)),
                wezterm.path: AppUsageRecord(launchCount: weztermOpens, lastLaunched: now.addingTimeInterval(-50)),
                browser.path: AppUsageRecord(launchCount: 99, lastLaunched: now)
            ]
            return SearchEngine().instantResults(query: query, apps: [weather, browser, wezterm], usage: usage, now: now)
                .compactMap { if case .app(let app, _) = $0 { return app.name } else { return nil } }
        }

        // A looser match never jumps above the prefix matches, however much it is used
        #expect(names("we", weatherOpens: 2, weztermOpens: 2) == ["WezTerm", "Weather", "Brave Web"])
        #expect(names("we", weatherOpens: 40, weztermOpens: 20) == ["Weather", "WezTerm", "Brave Web"])
        #expect(names("weather", weatherOpens: 1, weztermOpens: 20).first == "Weather")
    }

    @Test("Empty query lists most used items first, then recent ones without repeats")
    func homeSectionsSplitMostUsedAndRecent() {
        let now = Date()
        let usage: [String: AppUsageRecord] = [
            sampleApps[0].path: AppUsageRecord(launchCount: 20, lastLaunched: now.addingTimeInterval(-300)),
            sampleApps[1].path: AppUsageRecord(launchCount: 3, lastLaunched: now.addingTimeInterval(-60)),
            sampleApps[2].path: AppUsageRecord(launchCount: 1, lastLaunched: now.addingTimeInterval(-10))
        ]
        let home = SearchEngine().homeSections(apps: sampleApps, files: [], usage: usage, recentSearches: [], now: now)

        #expect(home.mostUsed.map(\.id) == ["app:\(sampleApps[0].id)", "app:\(sampleApps[1].id)"])
        #expect(home.recent.map(\.id) == ["app:\(sampleApps[2].id)"])
        #expect(home.screenshot == nil)
    }

    @Test("Empty query includes latest screenshot while preserving most used and bounding height")
    func homeSectionsWithLatestScreenshot() {
        let now = Date()
        let extraApps = (0..<10).map { i in
            AppItem(name: "App \(i)", path: "/Applications/App\(i).app")
        }
        var usage: [String: AppUsageRecord] = [:]
        for i in 0..<4 {
            usage[extraApps[i].path] = AppUsageRecord(launchCount: 10 - i, lastLaunched: now.addingTimeInterval(Double(-i * 60)))
        }
        for i in 4..<10 {
            usage[extraApps[i].path] = AppUsageRecord(launchCount: 1, lastLaunched: now.addingTimeInterval(Double(-i * 60)))
        }
        let shot = ScreenshotItem(url: URL(fileURLWithPath: "/Users/tester/Desktop/Screenshot 2026-12-26 at 10.00.00.png"), takenAt: now)

        let engine = SearchEngine()
        let withoutShot = engine.homeSections(apps: extraApps, files: [], usage: usage, recentSearches: [], latestScreenshot: nil, now: now)
        #expect(withoutShot.mostUsed.count == 4)
        #expect(withoutShot.recent.count == 4)
        #expect(withoutShot.screenshot == nil)
        #expect(withoutShot.all.count == 8)

        let withShot = engine.homeSections(apps: extraApps, files: [], usage: usage, recentSearches: [], latestScreenshot: shot, now: now)
        #expect(withShot.mostUsed.count == 4)
        #expect(withShot.recent.count == 2)
        #expect(withShot.screenshot == .screenshot(shot))
        #expect(withShot.all.count == 7)
        #expect(withShot.all.first == withoutShot.mostUsed.first)
        #expect(withShot.all.last == .screenshot(shot))
    }

    @Test("Empty query does not duplicate a screenshot that was also opened as a file")
    func homeSectionsDeduplicatesScreenshotFile() {
        let now = Date()
        let shotURL = URL(fileURLWithPath: "/Users/tester/Desktop/Screenshot 2026-12-26 at 10.00.00.png")
        let shotFile = FileItem(name: shotURL.lastPathComponent, path: shotURL.path, isDirectory: false)
        let otherFile = FileItem(name: "notes.md", path: "/Users/tester/Desktop/notes.md", isDirectory: false)
        let usage: [String: AppUsageRecord] = [
            shotFile.path: AppUsageRecord(launchCount: 1, lastLaunched: now.addingTimeInterval(-10)),
            otherFile.path: AppUsageRecord(launchCount: 1, lastLaunched: now.addingTimeInterval(-20))
        ]
        let shot = ScreenshotItem(url: shotURL, takenAt: now)

        let home = SearchEngine().homeSections(
            apps: [],
            files: [shotFile, otherFile],
            usage: usage,
            recentSearches: [],
            latestScreenshot: shot,
            now: now
        )
        #expect(home.recent.map(\.id) == ["file:\(otherFile.id)"])
        #expect(home.screenshot == .screenshot(shot))
    }

    @Test("RecentSearchStore deduplicates case-insensitively and caps list")
    func recentSearchStoreBehavior() {
        let suiteName = "com.personal.whereispp.test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = RecentSearchStore(defaults: defaults, maxCount: 3)
        let t0 = Date(timeIntervalSinceReferenceDate: 1000)
        store.record(query: "abandon", subtitle: "Dictionary", at: t0)
        store.record(query: "24 * 17", subtitle: "Calculator", at: t0.addingTimeInterval(10))
        store.record(query: "Abandon", subtitle: "Dictionary", at: t0.addingTimeInterval(20))
        store.record(query: "/vocab yoga", subtitle: "Vocabulary", at: t0.addingTimeInterval(30))
        store.record(query: "/ai hello", subtitle: "AI", at: t0.addingTimeInterval(40))

        let loaded = store.loadAll()
        #expect(loaded.count == 3)
        #expect(loaded.map(\.query) == ["/ai hello", "/vocab yoga", "Abandon"])
    }
}
