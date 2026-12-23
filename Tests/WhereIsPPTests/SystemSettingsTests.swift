import Testing
@testable import WhereIsPPCore

@Suite("SystemSettingsCatalog")
struct SystemSettingsTests {
    let sampleApps: [AppItem] = [
        AppItem(name: "Safari", bundleIdentifier: "com.apple.Safari", path: "/Applications/Safari.app"),
        AppItem(name: "Terminal", bundleIdentifier: "com.apple.Terminal", path: "/System/Applications/Utilities/Terminal.app")
    ]

    @Test("Brightness queries surface Displays settings pane first")
    func brightnessFindsDisplays() {
        let engine = SearchEngine()
        for query in ["brightness", "change brightness", "screen brightness", "night shift", "true tone"] {
            let results = engine.instantResults(query: query, apps: sampleApps, usage: [:])
            guard let first = results.first else {
                Issue.record("Expected results for '\(query)'")
                continue
            }
            if case .setting(let pane, _) = first {
                #expect(pane.id == "displays", "Expected Displays for '\(query)', got \(pane.title)")
            } else {
                Issue.record("Expected setting pane first for '\(query)'")
            }
        }
    }

    @Test("Common natural phrases match their exact macOS Settings pane")
    func naturalSettingQueries() {
        let engine = SearchEngine()
        let cases: [(String, String)] = [
            ("dark mode", "appearance"),
            ("adjust volume", "sound"),
            ("wifi", "wifi"),
            ("bluetooth", "bluetooth"),
            ("keyboard shortcuts", "keyboard"),
            ("battery health", "battery"),
            ("free disk space", "storage"),
            ("touch id", "touch-id"),
            ("login items", "login-items"),
            ("wallpaper", "wallpaper"),
            ("do not disturb", "focus")
        ]

        for (query, expectedId) in cases {
            let results = engine.instantResults(query: query, apps: sampleApps, usage: [:])
            if case .setting(let pane, _) = results.first {
                #expect(pane.id == expectedId, "For '\(query)' expected \(expectedId), got \(pane.id)")
            } else {
                Issue.record("Expected setting pane \(expectedId) first for '\(query)'")
            }
        }
    }

    @Test("Exact app match still ranks ahead of settings")
    func exactAppBeatsSettings() {
        let engine = SearchEngine()
        let results = engine.instantResults(query: "Safari", apps: sampleApps, usage: [:])
        if case .app(let app, _) = results.first {
            #expect(app.name == "Safari")
        } else {
            Issue.record("Expected Safari app first")
        }
    }

    @Test("Every settings pane has a valid x-apple.systempreferences URL")
    func allPaneURLsValid() {
        for pane in SystemSettingsCatalog.allPanes {
            #expect(pane.urlString.hasPrefix("x-apple.systempreferences:"))
            #expect(pane.url != nil)
        }
    }
}
