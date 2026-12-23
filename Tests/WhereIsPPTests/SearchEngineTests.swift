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
            "/Applications/Safari.app": AppUsageRecord(launchCount: 2, lastLaunched: now.addingTimeInterval(-3600)),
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
}
