import Foundation
import Testing
@testable import WhereIsPPCore

@Suite("FileSearch")
struct FileSearchTests {
    private let fakeHome = "/Users/tester"

    @Test("Path filter excludes noisy directories, dotfiles, and .app bundles")
    func pathFilterExclusions() {
        #expect(FilePathFilter.shouldExclude(path: "/Users/tester/Library/Caches/foo", homePath: fakeHome))
        #expect(FilePathFilter.shouldExclude(path: "/Users/tester/github/app/node_modules/pkg", homePath: fakeHome))
        #expect(FilePathFilter.shouldExclude(path: "/Users/tester/github/app/.git/config", homePath: fakeHome))
        #expect(FilePathFilter.shouldExclude(path: "/Users/tester/github/app/.build/debug", homePath: fakeHome))
        #expect(FilePathFilter.shouldExclude(path: "/Users/tester/.zshrc", homePath: fakeHome))
        #expect(FilePathFilter.shouldExclude(path: "/Applications/Safari.app", homePath: fakeHome))
        #expect(FilePathFilter.shouldExclude(path: "/Applications/Xcode.app/Contents/Info.plist", homePath: fakeHome))

        #expect(!FilePathFilter.shouldExclude(path: "/Users/tester/github/WhereIsPP", homePath: fakeHome))
        #expect(!FilePathFilter.shouldExclude(path: "/Users/tester/Documents/resume.pdf", homePath: fakeHome))
        #expect(!FilePathFilter.shouldExclude(path: "/Users/tester/Downloads/invoice-2026.csv", homePath: fakeHome))
    }

    @Test("displayParentPath shortens home directory with tilde")
    func displayParentPathFormatting() {
        let item = FileItem(name: "WhereIsPP", path: "/Users/tester/github/WhereIsPP", isDirectory: true)
        #expect(item.displayParentPath(homePath: fakeHome) == "~/github")

        let topLevel = FileItem(name: "Documents", path: "/Users/tester/Documents", isDirectory: true)
        #expect(topLevel.displayParentPath(homePath: fakeHome) == "~")
    }

    @Test("ShallowFileIndexer scans allowed items and skips hidden/excluded dirs")
    func shallowScan() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("whereispp-files-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let notesDir = root.appendingPathComponent("Notes", isDirectory: true)
        let nodeModules = root.appendingPathComponent("node_modules", isDirectory: true)
        let hiddenDir = root.appendingPathComponent(".secret", isDirectory: true)
        try FileManager.default.createDirectory(at: notesDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: nodeModules, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: hiddenDir, withIntermediateDirectories: true)

        try Data("hello".utf8).write(to: notesDir.appendingPathComponent("plan.md"))
        try Data("skip".utf8).write(to: nodeModules.appendingPathComponent("index.js"))
        try Data("skip".utf8).write(to: hiddenDir.appendingPathComponent("key.txt"))

        let indexer = ShallowFileIndexer(
            roots: [ShallowFileIndexer.Root(url: root, maxDepth: 2)],
            homePath: root.standardizedFileURL.path
        )
        let scanned = indexer.scan()
        let names = Set(scanned.map(\.name))

        #expect(names.contains("Notes"))
        #expect(names.contains("plan.md"))
        #expect(!names.contains("node_modules"))
        #expect(!names.contains("index.js"))
        #expect(!names.contains(".secret"))
        #expect(!names.contains("key.txt"))
    }

    @Test("Spotlight predicate escapes special characters and requires >= 2 chars")
    func spotlightPredicate() {
        #expect(SpotlightFileSearcher.buildSpotlightPredicate(for: "a") == nil)
        #expect(SpotlightFileSearcher.buildSpotlightPredicate(for: "   ") == nil)

        let pred = SpotlightFileSearcher.buildSpotlightPredicate(for: "tax 2026")
        #expect(pred != nil)
        #expect(pred?.contains("\"*tax*\"cd") == true)
        #expect(pred?.contains("\"*2026*\"cd") == true)
        #expect(pred?.contains("com.apple.application-bundle") == true)
    }

    @Test("Usable files are found behind many excluded ones, and the limit counts only usable files")
    func usableResultsSkipExcluded() {
        let noise = (0..<5_000).map { "/Users/tester/github/app/node_modules/p\($0)/README.md" }
        let wanted = (0..<10).map { "/Users/tester/github/app\($0)/README.md" }
        let paths = noise + wanted

        func search(limit: Int, shouldStop: () -> Bool = { false }) -> [String] {
            SpotlightFileSearcher.usableResults(
                count: paths.count, limit: limit, homePath: fakeHome, shouldStop: shouldStop, pathAt: { paths[$0] }
            ).map(\.path)
        }

        #expect(search(limit: 40) == wanted)
        #expect(search(limit: 3) == Array(wanted.prefix(3)))
        #expect(search(limit: 40, shouldStop: { true }).isEmpty)
    }

    @Test("Spotlight searches the folders in home, but not Library or hidden ones")
    func searchScopesSkipExcluded() throws {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent("whereispp-home-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: home) }
        for name in ["Documents", "Library", ".cache"] {
            try FileManager.default.createDirectory(at: home.appendingPathComponent(name), withIntermediateDirectories: true)
        }

        let scopes = SpotlightFileSearcher(scopeURL: home).searchScopes()
        #expect(scopes.map { URL(fileURLWithPath: $0).lastPathComponent } == ["Documents"])
    }

    @Test("FileRanker supports fuzzy acronyms, deduplication, and stem matching")
    func rankingAndDedup() {
        let now = Date()
        let candidates = [
            FileItem(name: "in-my-life", path: "/Users/tester/github/in-my-life", isDirectory: true, modifiedAt: now),
            FileItem(name: "in-my-life", path: "/Users/tester/github/in-my-life", isDirectory: true, modifiedAt: now),
            FileItem(name: "quarterly-report.pdf", path: "/Users/tester/Documents/quarterly-report.pdf", isDirectory: false, modifiedAt: now.addingTimeInterval(-3600)),
            FileItem(name: "README.md", path: "/Users/tester/github/WhereIsPP/README.md", isDirectory: false, modifiedAt: now)
        ]

        let acronym = FileRanker.rank(query: "iml", candidates: candidates, usage: [:], now: now)
        #expect(acronym.count == 1)
        #expect(acronym.first?.0.name == "in-my-life")

        let stem = FileRanker.rank(query: "quarterly-report", candidates: candidates, usage: [:], now: now)
        #expect(stem.first?.0.name == "quarterly-report.pdf")

        let parentAndName = FileRanker.rank(query: "whereispp readme", candidates: candidates, usage: [:], now: now)
        #expect(parentAndName.first?.0.name == "README.md")
    }

    @Test("SearchEngine places files below apps and above dictionary during merge")
    func searchEngineOrdering() {
        let engine = SearchEngine()
        let apps = [AppItem(name: "Notes", path: "/System/Applications/Notes.app")]
        let files = [FileItem(name: "notes-todo.md", path: "/Users/tester/Documents/notes-todo.md", isDirectory: false)]
        let dict = DictionaryEntry(word: "notes", summary: "plural of note", fullDefinition: "plural of note")

        let instant = engine.instantResults(query: "notes", apps: apps, usage: [:], files: files)
        let merged = engine.merge(instant: instant, dictionaryEntry: dict, promoteDictionary: false)

        #expect(merged.count == 3)
        if case .app(let app, _) = merged[0] { #expect(app.name == "Notes") } else { Issue.record("Expected app first") }
        if case .file(let file, _) = merged[1] { #expect(file.name == "notes-todo.md") } else { Issue.record("Expected file second") }
        if case .dictionary(let entry) = merged[2] { #expect(entry.word == "notes") } else { Issue.record("Expected dictionary third") }

        // Updating files later preserves the existing dictionary row at the end
        let updatedFiles: [SearchResult] = [
            .file(FileItem(name: "notes-2026.md", path: "/Users/tester/Documents/notes-2026.md", isDirectory: false), score: 5000)
        ]
        let afterSpotlight = engine.merge(instant: merged, fileResults: updatedFiles, dictionaryEntry: nil, promoteDictionary: false)
        #expect(afterSpotlight.count == 3)
        if case .file(let file, _) = afterSpotlight[1] { #expect(file.name == "notes-2026.md") } else { Issue.record("Expected updated file") }
        if case .dictionary(let entry) = afterSpotlight[2] { #expect(entry.word == "notes") } else { Issue.record("Expected dictionary preserved") }
    }
}
