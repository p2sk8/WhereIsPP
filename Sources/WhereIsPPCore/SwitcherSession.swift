import Foundation

public struct SwitcherApp: Equatable, Identifiable, Sendable {
    public let id: Int32
    public var name: String
    public var isHidden: Bool
    public var isQuitting = false
    /// Nil until the window titles have been read.
    public var windowTitles: [String]?

    public init(id: Int32, name: String, isHidden: Bool = false, windowTitles: [String]? = nil) {
        self.id = id
        self.name = name
        self.isHidden = isHidden
        self.windowTitles = windowTitles
    }

    public static let finderBundleID = "com.apple.finder"

    /// Finder is always running, so it is left out unless the user wants it.
    public static func isListed(bundleID: String?, showsFinder: Bool) -> Bool {
        showsFinder || bundleID != finderBundleID
    }
}

/// What is listed and picked while the switcher is open.
public struct SwitcherSession: Equatable, Sendable {
    public private(set) var apps: [SwitcherApp]
    public private(set) var selectedIndex: Int
    /// Nil until the user picks a window. Then the app comes forward as it was last left.
    public private(set) var chosenWindow: Int?

    /// `apps` must be in order of last use. Nil when there is nothing to switch to.
    public init?(apps: [SwitcherApp], frontID: Int32?, delta: Int) {
        guard !apps.isEmpty else { return nil }
        self.apps = apps
        // One step from the app in front. If the front app is not listed, such as the launcher itself,
        // one step forward is the first app.
        let start = apps.first?.id == frontID ? 0 : (delta > 0 ? -1 : 0)
        selectedIndex = Self.wrap(start + delta, apps.count)
    }

    public var selected: SwitcherApp { apps[selectedIndex] }

    /// The highlighted window: the chosen one, or the first.
    public var highlightedWindow: Int { chosenWindow ?? 0 }

    public mutating func move(_ delta: Int) {
        selectedIndex = Self.wrap(selectedIndex + delta, apps.count)
        chosenWindow = nil
    }

    public mutating func select(id: Int32) {
        guard let index = apps.firstIndex(where: { $0.id == id }), index != selectedIndex else { return }
        selectedIndex = index
        chosenWindow = nil
    }

    public mutating func moveWindow(_ delta: Int) {
        guard !selected.isHidden, let count = selected.windowTitles?.count, count > 1 else { return }
        chosenWindow = Self.wrap(highlightedWindow + delta, count)
    }

    public mutating func chooseWindow(_ index: Int) {
        guard let count = selected.windowTitles?.count, (0..<count).contains(index) else { return }
        chosenWindow = index
    }

    public mutating func setWindowTitles(_ titles: [String], for id: Int32) {
        guard let index = apps.firstIndex(where: { $0.id == id }) else { return }
        apps[index].windowTitles = titles
        if index == selectedIndex, let chosen = chosenWindow, chosen >= titles.count { chosenWindow = nil }
    }

    public mutating func setHidden(_ hidden: Bool, for id: Int32) {
        guard let index = apps.firstIndex(where: { $0.id == id }) else { return }
        apps[index].isHidden = hidden
        if index == selectedIndex { chosenWindow = nil }
    }

    public mutating func setQuitting(for id: Int32) {
        guard let index = apps.firstIndex(where: { $0.id == id }) else { return }
        apps[index].isQuitting = true
    }

    /// Returns false when no apps are left.
    public mutating func remove(id: Int32) -> Bool {
        guard let index = apps.firstIndex(where: { $0.id == id }) else { return !apps.isEmpty }
        guard apps.count > 1 else { return false }
        apps.remove(at: index)
        if index < selectedIndex {
            selectedIndex -= 1
        } else if index == selectedIndex {
            selectedIndex = min(selectedIndex, apps.count - 1)
            chosenWindow = nil
        }
        return true
    }

    private static func wrap(_ index: Int, _ count: Int) -> Int {
        ((index % count) + count) % count
    }
}

/// Remembers which app was in front last.
public struct AppUseOrder: Equatable, Sendable {
    public private(set) var ids: [Int32]

    public init(_ ids: [Int32] = []) {
        self.ids = ids
    }

    public mutating func touch(_ id: Int32) {
        ids.removeAll { $0 == id }
        ids.insert(id, at: 0)
    }

    public mutating func remove(_ id: Int32) {
        ids.removeAll { $0 == id }
    }

    /// Sorts by last use. Apps that were never in front come last and keep their order.
    public func sorted(_ running: [Int32]) -> [Int32] {
        let known = ids.filter(running.contains)
        return known + running.filter { !known.contains($0) }
    }
}

/// Why the switcher does or does not take Command Tab.
public enum SwitcherStatus: Equatable, Sendable {
    case off
    case needsPermission
    case otherSwitcher(name: String)
    case failed
    case on

    /// Other apps that take Command Tab themselves.
    public static let otherSwitchers = [
        "pro.bettercmdtab.BetterCmdTab": "BetterCmdTab",
        "com.lwouis.alt-tab-macos": "AltTab"
    ]

    /// `failed` is not decided here: it is set when macOS refuses the key listener.
    public static func decide(isEnabled: Bool, isTrusted: Bool, runningBundleIDs: some Sequence<String>) -> SwitcherStatus {
        guard isEnabled else { return .off }
        if let name = runningBundleIDs.lazy.compactMap({ otherSwitchers[$0] }).first {
            return .otherSwitcher(name: name)
        }
        return isTrusted ? .on : .needsPermission
    }
}
