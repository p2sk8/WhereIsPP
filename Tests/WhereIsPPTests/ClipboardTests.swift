import AppKit
import Foundation
import Testing
@testable import WhereIsPPCore

private func makePNG(width: Int = 8, height: Int = 6, type: NSBitmapImageRep.FileType = .png) -> Data {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height, bitsPerSample: 8, samplesPerPixel: 4,
        hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    )!
    return rep.representation(using: type, properties: [:])!
}

private func temporaryDirectory() -> URL {
    FileManager.default.temporaryDirectory.appendingPathComponent("whereispp-\(UUID().uuidString)", isDirectory: true)
}

@Suite("ClipboardStore")
struct ClipboardStoreTests {
    private let now = Date(timeIntervalSinceReferenceDate: 800_000_000)

    private func withStore(_ limits: ClipboardLimits = ClipboardLimits(), _ body: (ClipboardStore) throws -> Void) rethrows {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        try body(ClipboardStore(directory: directory, limits: limits, now: now))
    }

    private func contentFiles(_ store: ClipboardStore) -> Int {
        (try? FileManager.default.contentsOfDirectory(atPath: store.directory.appendingPathComponent("content").path).count) ?? 0
    }

    @Test("Newest first, and a repeated copy moves to the top")
    func orderAndRepeats() {
        withStore { store in
            store.addText("one", source: "com.a", now: now)
            store.addText("two", source: "com.a", now: now.addingTimeInterval(1))
            store.addText("three", source: "com.a", now: now.addingTimeInterval(2))
            store.addText("one", source: "com.b", now: now.addingTimeInterval(3))
            #expect(store.items.map(\.preview) == ["one", "three", "two"])
            #expect(store.items[0].sourceBundleID == "com.b")
            #expect(contentFiles(store) == 3)
        }
    }

    @Test("Keeps 100 items and deletes the files of dropped ones")
    func itemLimit() {
        withStore { store in
            for index in 0..<105 {
                store.addText("item \(index)", source: nil, now: now.addingTimeInterval(Double(index)))
            }
            #expect(store.items.count == 100)
            #expect(store.items.first?.preview == "item 104")
            #expect(store.items.last?.preview == "item 5")
            #expect(contentFiles(store) == 100)
        }
    }

    @Test("Items disappear after 7 days, also when the app was closed")
    func expiry() {
        withStore { store in
            let day: TimeInterval = 86_400
            store.addText("old", source: nil, now: now)
            store.addText("newer", source: nil, now: now.addingTimeInterval(day))
            store.removeExpired(now: now.addingTimeInterval(7 * day - 1))
            #expect(store.items.count == 2)

            let reopened = ClipboardStore(directory: store.directory, now: now.addingTimeInterval(7 * day))
            #expect(reopened.items.map(\.preview) == ["newer"])
            #expect(contentFiles(reopened) == 1)
        }
    }

    @Test("Skips empty and very large copies")
    func sizes() {
        var limits = ClipboardLimits()
        limits.maxBytes = 20
        withStore(limits) { store in
            #expect(!store.addText(" \n ", source: nil, now: now))
            #expect(!store.addText(String(repeating: "a", count: 21), source: nil, now: now))
            #expect(!store.addImage(makePNG(), width: 8, height: 6, source: nil, now: now))
            #expect(store.addText(String(repeating: "a", count: 20), source: nil, now: now))
        }
        #expect(ClipboardLimits().maxBytes == 10 * 1024 * 1024)
    }

    @Test("Keeps the exact text and tells links from text")
    func kinds() {
        withStore { store in
            let text = "  keep\n\tspaces สวัสดี \n"
            store.addText(text, source: nil, now: now)
            #expect(store.content(of: store.items[0]) == Data(text.utf8))
            #expect(store.items[0].kind == .text)
            store.addText("https://example.com/a?b=c", source: nil, now: now)
            #expect(store.items[0].kind == .link)
            store.addText("see https://example.com", source: nil, now: now)
            #expect(store.items[0].kind == .text)
        }
    }

    @Test("Search needs every word and ignores case")
    func search() {
        withStore { store in
            store.addText("Buy green tea", source: nil, now: now)
            store.addText("Buy coffee", source: nil, now: now)
            store.addImage(makePNG(), width: 8, height: 6, source: nil, now: now)
            #expect(store.search("TEA buy").map(\.preview) == ["Buy green tea"])
            #expect(store.search("image").map(\.kind) == [.image])
            #expect(store.search("  ").count == 3)
            #expect(store.search("nothing").isEmpty)
        }
    }

    @Test("Deleting one or all also deletes the files")
    func deleting() {
        withStore { store in
            store.addText("one", source: nil, now: now)
            store.addText("two", source: nil, now: now)
            store.remove(store.items[0].id)
            #expect(store.items.map(\.preview) == ["one"])
            #expect(contentFiles(store) == 1)
            store.removeAll()
            #expect(store.items.isEmpty)
            #expect(contentFiles(store) == 0)
            #expect(ClipboardStore(directory: store.directory, now: now).items.isEmpty)
        }
    }

    @Test("Only the user can read the folder and files, and hidden leftovers are removed")
    func privateFiles() throws {
        try withStore { store in
            store.addText("one", source: nil, now: now)
            func mode(_ url: URL) throws -> Int? {
                try FileManager.default.attributesOfItem(atPath: url.path)[.posixPermissions] as? Int
            }
            #expect(try mode(store.directory) == 0o700)
            #expect(try mode(store.directory.appendingPathComponent("history.json")) == 0o600)
            #expect(try mode(store.contentURL(for: store.items[0].id)) == 0o600)

            try Data("{".utf8).write(to: store.directory.appendingPathComponent("history.json"))
            let broken = ClipboardStore(directory: store.directory, now: now)
            #expect(broken.items.isEmpty)
            #expect(contentFiles(broken) == 0)
        }
    }
}

@Suite("ClipboardMonitor")
@MainActor
struct ClipboardMonitorTests {
    private func withMonitor(turnedOn: Bool = true, _ body: @MainActor (ClipboardMonitor, NSPasteboard) async throws -> Void) async rethrows {
        let pasteboard = NSPasteboard(name: .init("whereispp.test.\(UUID().uuidString)"))
        let directory = temporaryDirectory()
        let suite = "com.personal.whereispp.test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        let monitor = ClipboardMonitor(
            pasteboard: pasteboard,
            store: ClipboardStore(directory: directory),
            defaults: defaults,
            ownBundleID: "com.personal.whereispp",
            checkInterval: 3_600, // the tests check by hand
            settleDelay: .milliseconds(10)
        )
        defer {
            monitor.setPaused(true)
            pasteboard.releaseGlobally()
            defaults.removePersistentDomain(forName: suite)
            try? FileManager.default.removeItem(at: directory)
        }
        if turnedOn {
            monitor.turnOn()
            monitor.appBecameFront("com.example.editor")
        }
        try await body(monitor, pasteboard)
    }

    private func copy(_ text: String, marks: [String] = [], on pasteboard: NSPasteboard) {
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        for mark in marks { pasteboard.setString("", forType: .init(mark)) }
    }

    @Test("Saves nothing until the user turns it on, nor what was copied before")
    func offByDefault() async {
        await withMonitor(turnedOn: false) { monitor, pasteboard in
            monitor.start()
            copy("before", on: pasteboard)
            await monitor.checkForChange()?.value
            #expect(monitor.items.isEmpty)

            monitor.turnOn()
            monitor.appBecameFront("com.example.editor")
            await monitor.checkForChange()?.value
            #expect(monitor.items.isEmpty)

            copy("after", on: pasteboard)
            await monitor.checkForChange()?.value
            #expect(monitor.items.map(\.preview) == ["after"])
            #expect(monitor.items.first?.sourceBundleID == "com.example.editor")
        }
    }

    @Test("Secret, temporary and generated copies are skipped", arguments: [
        "org.nspasteboard.ConcealedType", "org.nspasteboard.TransientType", "org.nspasteboard.AutoGeneratedType",
        "com.apple.is-remote-clipboard"
    ])
    func secretTypes(mark: String) async {
        await withMonitor { monitor, pasteboard in
            copy("made-up secret", marks: [mark], on: pasteboard)
            await monitor.checkForChange()?.value
            #expect(monitor.items.isEmpty)
        }
    }

    @Test("A secret mark added just after the text still counts")
    func lateSecretMark() async {
        await withMonitor { monitor, pasteboard in
            copy("made-up secret", on: pasteboard)
            let task = monitor.checkForChange()
            pasteboard.setString("", forType: .init("org.nspasteboard.ConcealedType"))
            await task?.value
            #expect(monitor.items.isEmpty)
        }
    }

    @Test("Copies made in password apps are skipped, also when leaving the app right away", arguments: [
        "com.apple.Passwords", "com.apple.keychainaccess", "com.1password.1password", "com.agilebits.onepassword7", "com.bitwarden.desktop"
    ])
    func passwordApps(app: String) async {
        await withMonitor { monitor, pasteboard in
            monitor.appBecameFront(app)
            copy("made-up secret", on: pasteboard)
            await monitor.checkForChange()?.value
            #expect(monitor.items.isEmpty)

            let leaving = Date()
            copy("made-up secret 2", on: pasteboard)
            monitor.appBecameFront("com.example.editor", now: leaving)
            await monitor.checkForChange(now: leaving)?.value
            copy("made-up secret 3", on: pasteboard)
            await monitor.checkForChange(now: leaving.addingTimeInterval(0.5))?.value
            #expect(monitor.items.isEmpty)

            copy("normal", on: pasteboard)
            await monitor.checkForChange(now: leaving.addingTimeInterval(5))?.value
            #expect(monitor.items.map(\.preview) == ["normal"])
        }
    }

    @Test("Copies made by WhereIsPP do not come back as new items")
    func ownCopies() async {
        await withMonitor { monitor, pasteboard in
            copy("one", on: pasteboard)
            await monitor.checkForChange()?.value
            copy("two", on: pasteboard)
            await monitor.checkForChange()?.value

            #expect(monitor.copy(monitor.items[1]))
            #expect(pasteboard.string(forType: .string) == "one")
            #expect(monitor.checkForChange() == nil)
            #expect(monitor.items.map(\.preview) == ["one", "two"])

            monitor.copy(text: "calculator result")
            monitor.copy(png: makePNG())
            #expect(monitor.checkForChange() == nil)
            #expect(monitor.items.count == 2)

            // Text copied by hand inside the launcher, such as a pasted key
            monitor.appBecameFront("com.personal.whereispp")
            copy("typed in the launcher", on: pasteboard)
            await monitor.checkForChange()?.value
            #expect(monitor.items.count == 2)
        }
    }

    @Test("Nothing copied during a pause is saved")
    func pause() async {
        await withMonitor { monitor, pasteboard in
            monitor.setPaused(true)
            copy("hidden", on: pasteboard)
            await monitor.checkForChange()?.value
            monitor.setPaused(false)
            monitor.appBecameFront("com.example.editor")
            await monitor.checkForChange()?.value
            #expect(monitor.items.isEmpty)
        }
    }

    @Test("Saves images as PNG and copies them back, and ignores copied files")
    func images() async throws {
        try await withMonitor { monitor, pasteboard in
            pasteboard.clearContents()
            pasteboard.setData(makePNG(width: 30, height: 20, type: .tiff), forType: .tiff)
            await monitor.checkForChange()?.value
            let item = try #require(monitor.items.first)
            #expect(item.kind == .image)
            #expect(item.pixelWidth == 30 && item.pixelHeight == 20)

            #expect(monitor.copy(item))
            let png = try #require(pasteboard.data(forType: .png))
            #expect(png.starts(with: [0x89, 0x50, 0x4E, 0x47]))
            #expect(pasteboard.data(forType: .tiff) != nil)

            pasteboard.clearContents()
            pasteboard.writeObjects([URL(fileURLWithPath: "/tmp/made-up.txt") as NSURL])
            await monitor.checkForChange()?.value
            #expect(monitor.items.count == 1)
        }
    }

    @Test("A picture copied from a browser is an image, a copied table is text")
    func mixedContent() async {
        await withMonitor { monitor, pasteboard in
            copy("https://example.com/cat.png", on: pasteboard)
            pasteboard.setData(makePNG(), forType: .png)
            await monitor.checkForChange()?.value
            #expect(monitor.items.first?.kind == .image)

            copy("a\tb\n1\t2", on: pasteboard)
            pasteboard.setData(makePNG(), forType: .png)
            await monitor.checkForChange()?.value
            #expect(monitor.items.first?.kind == .text)
        }
    }
}

@Suite("ScreenshotFinder")
struct ScreenshotFinderTests {
    private func withFolder(_ body: (URL) throws -> Void) throws {
        let folder = temporaryDirectory()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder.path)
            try? FileManager.default.removeItem(at: folder)
        }
        try body(folder)
    }

    private func addFile(_ name: String, in folder: URL, age: TimeInterval, marked: Bool) throws {
        let url = folder.appendingPathComponent(name)
        try makePNG().write(to: url)
        try FileManager.default.setAttributes([.creationDate: Date(timeIntervalSinceNow: -age)], ofItemAtPath: url.path)
        if marked {
            let value = try PropertyListSerialization.data(fromPropertyList: true, format: .binary, options: 0)
            _ = value.withUnsafeBytes {
                setxattr(url.path, "com.apple.metadata:kMDItemIsScreenCapture", $0.baseAddress, value.count, 0, 0)
            }
        }
    }

    private func names(_ result: ScreenshotFinder.Result) -> [String]? {
        guard case .found(let items) = result else { return nil }
        return items.map(\.url.lastPathComponent)
    }

    @Test("Finds screenshots by their macOS mark in any language, newest first")
    func findsMarked() throws {
        try withFolder { folder in
            try addFile("ภาพถ่ายหน้าจอ 1.png", in: folder, age: 300, marked: true)
            try addFile("Bildschirmfoto.png", in: folder, age: 100, marked: true)
            try addFile("holiday.png", in: folder, age: 10, marked: false)
            try addFile("Screenshot 2026-01-02 at 10.00.00.png", in: folder, age: 200, marked: false)
            try addFile("recording.mov", in: folder, age: 5, marked: true)
            let result = ScreenshotFinder(folder: folder).find()
            #expect(names(result) == ["Bildschirmfoto.png", "Screenshot 2026-01-02 at 10.00.00.png", "ภาพถ่ายหน้าจอ 1.png"])
        }
    }

    @Test("Shows only the newest 12")
    func limit() throws {
        try withFolder { folder in
            for index in 0..<15 { try addFile("\(index).png", in: folder, age: Double(index) * 60 + 1, marked: true) }
            #expect(names(ScreenshotFinder(folder: folder).find()) == (0..<12).map { "\($0).png" })
        }
    }

    @Test("No access, a missing folder and an empty folder are told apart")
    func problems() throws {
        try withFolder { folder in
            #expect(ScreenshotFinder(folder: folder).find() == .found([]))
            let missing = folder.appendingPathComponent("missing")
            #expect(ScreenshotFinder(folder: missing).find() == .failed(folder: missing))
            try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: folder.path)
            #expect(ScreenshotFinder(folder: folder).find() == .accessDenied(folder: folder))
        }
    }

    @Test("findLatest returns only the newest screenshot, or nil when unavailable")
    func findLatest() throws {
        try withFolder { folder in
            #expect(ScreenshotFinder(folder: folder).findLatest() == nil)
            try addFile("older.png", in: folder, age: 300, marked: true)
            try addFile("newest.png", in: folder, age: 30, marked: true)
            try addFile("not-a-shot.png", in: folder, age: 5, marked: false)
            let latest = ScreenshotFinder(folder: folder).findLatest()
            #expect(latest?.url.lastPathComponent == "newest.png")

            let missing = folder.appendingPathComponent("missing")
            #expect(ScreenshotFinder(folder: missing).findLatest() == nil)
        }
    }

    @Test("Uses the macOS folder setting, or the Desktop")
    func folderSetting() {
        let home = URL(fileURLWithPath: "/Users/tester", isDirectory: true)
        func path(_ setting: String?) -> String { ScreenshotFinder.systemFolder(setting: setting, home: home).path }
        #expect(path("~/Documents/Screenshot") == "/Users/tester/Documents/Screenshot")
        #expect(path("/Volumes/Shots") == "/Volumes/Shots")
        #expect(path("file:///Users/tester/My%20Shots/") == "/Users/tester/My Shots")
        #expect(path(nil) == "/Users/tester/Desktop")
        #expect(path("") == "/Users/tester/Desktop")
    }
}
