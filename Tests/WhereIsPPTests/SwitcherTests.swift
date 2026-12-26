import Testing
@testable import WhereIsPPCore

private typealias Key = SwitcherKeys.Key
private typealias Modifiers = SwitcherKeys.Modifiers

@Suite("SwitcherKeys")
struct SwitcherKeysTests {
    private func opened() -> SwitcherKeys {
        var keys = SwitcherKeys()
        _ = keys.handle(.keyDown(code: Key.tab, isRepeat: false), modifiers: .command)
        return keys
    }

    @Test("Command Tab opens, and letting go of Command switches")
    func quickTap() {
        var keys = SwitcherKeys()
        let first = keys.handle(.keyDown(code: Key.tab, isRepeat: false), modifiers: .command)
        #expect(first == .init(action: .begin(delta: 1), swallow: true))
        let second = keys.handle(.keyUp(code: Key.tab), modifiers: .command)
        #expect(second == .init(action: nil, swallow: true))
        let third = keys.handle(.modifiersChanged, modifiers: [])
        #expect(third == .init(action: .commit, swallow: false))
        #expect(!keys.isActive)
    }

    @Test("Command Shift Tab opens backwards, and letting go of only Shift keeps it open")
    func backwards() {
        var keys = SwitcherKeys()
        let first = keys.handle(.keyDown(code: Key.tab, isRepeat: false), modifiers: [.command, .shift])
        #expect(first.action == .begin(delta: -1))
        let second = keys.handle(.modifiersChanged, modifiers: .command)
        #expect(second == .init(action: nil, swallow: false))
        #expect(keys.isActive)
    }

    @Test("Other keys and shortcuts are left alone while closed", arguments: [
        (Key.tab, Modifiers()), (Key.tab, Modifiers.control), (Key.tab, Modifiers([.command, .option])),
        (Key.tab, Modifiers.option), (Key.q, Modifiers.command), (Key.h, Modifiers.command), (Key.escape, Modifiers())
    ])
    func leavesOthersAlone(code: Int, modifiers: SwitcherKeys.Modifiers) {
        var keys = SwitcherKeys()
        let first = keys.handle(.keyDown(code: code, isRepeat: false), modifiers: modifiers)
        #expect(first == .init(action: nil, swallow: false))
        let second = keys.handle(.keyUp(code: code), modifiers: modifiers)
        #expect(second == .init(action: nil, swallow: false))
    }

    @Test("Keys while open", arguments: [
        (Key.tab, SwitcherKeys.Action.move(delta: 1)), (Key.right, .move(delta: 1)), (Key.left, .move(delta: -1)),
        (Key.down, .moveWindow(delta: 1)), (Key.up, .moveWindow(delta: -1)),
        (Key.h, .toggleHidden), (Key.q, .quit), (Key.returnKey, .commit), (Key.escape, .cancel)
    ])
    func openKeys(code: Int, action: SwitcherKeys.Action) {
        var keys = opened()
        let first = keys.handle(.keyDown(code: code, isRepeat: false), modifiers: .command)
        #expect(first == .init(action: action, swallow: true))
    }

    @Test("Holding Q or H acts once, and other letters never reach the front app")
    func heldAndUnknownKeys() {
        var keys = opened()
        let first = keys.handle(.keyDown(code: Key.q, isRepeat: true), modifiers: .command)
        #expect(first == .init(action: nil, swallow: true))
        let second = keys.handle(.keyDown(code: Key.h, isRepeat: true), modifiers: .command)
        #expect(second == .init(action: nil, swallow: true))
        let third = keys.handle(.keyDown(code: 13, isRepeat: false), modifiers: .command)
        #expect(third == .init(action: nil, swallow: true))
    }

    @Test("Escape closes without switching, and its held key does not reach the front app")
    func escape() {
        var keys = opened()
        _ = keys.handle(.keyDown(code: Key.escape, isRepeat: false), modifiers: .command)
        let first = keys.handle(.keyDown(code: Key.escape, isRepeat: true), modifiers: .command)
        #expect(first == .init(action: nil, swallow: true))
        let second = keys.handle(.keyUp(code: Key.escape), modifiers: .command)
        #expect(second.swallow)
        let third = keys.handle(.modifiersChanged, modifiers: [])
        #expect(third.action == nil)
        let fourth = keys.handle(.keyDown(code: Key.escape, isRepeat: false), modifiers: [])
        #expect(!fourth.swallow)
    }
}

@Suite("SwitcherSession")
struct SwitcherSessionTests {
    private let apps = [
        SwitcherApp(id: 1, name: "One", windowTitles: ["a", "b", "c"]),
        SwitcherApp(id: 2, name: "Two", windowTitles: ["d", "e"]),
        SwitcherApp(id: 3, name: "Three")
    ]

    @Test("Opens on the app used before this one")
    func startsOnLastApp() throws {
        #expect(try #require(SwitcherSession(apps: apps, frontID: 1, delta: 1)).selected.id == 2)
        #expect(try #require(SwitcherSession(apps: apps, frontID: 1, delta: -1)).selected.id == 3)
        #expect(try #require(SwitcherSession(apps: apps, frontID: 99, delta: 1)).selected.id == 1)
        #expect(try #require(SwitcherSession(apps: apps, frontID: 99, delta: -1)).selected.id == 3)
        #expect(try #require(SwitcherSession(apps: [apps[0]], frontID: 1, delta: 1)).selected.id == 1)
        #expect(SwitcherSession(apps: [], frontID: 1, delta: 1) == nil)
    }

    @Test("Finder is left out unless turned on, and other apps always stay")
    func finderIsOptional() {
        #expect(!SwitcherApp.isListed(bundleID: "com.apple.finder", showsFinder: false))
        #expect(SwitcherApp.isListed(bundleID: "com.apple.finder", showsFinder: true))
        #expect(SwitcherApp.isListed(bundleID: "com.apple.Safari", showsFinder: false))
        #expect(SwitcherApp.isListed(bundleID: nil, showsFinder: false))
    }

    @Test("From Finder, a quick tap goes to the last used other app", arguments: [
        (false, Int32(20)), (true, Int32(20))
    ])
    func quickTapFromFinder(showsFinder: Bool, expected: Int32) throws {
        let bundleIDs: [Int32: String] = [10: "com.apple.finder", 20: "com.apple.Safari", 30: "com.apple.Notes"]
        var order = AppUseOrder([20, 30])
        order.touch(10)
        let listed = order.sorted([30, 20, 10])
            .filter { SwitcherApp.isListed(bundleID: bundleIDs[$0], showsFinder: showsFinder) }
            .map { SwitcherApp(id: $0, name: "App") }
        #expect(listed.contains { $0.id == 10 } == showsFinder)
        #expect(try #require(SwitcherSession(apps: listed, frontID: 10, delta: 1)).selected.id == expected)
    }

    @Test("Moves in a circle, and changing app forgets the chosen window")
    func moving() throws {
        var session = try #require(SwitcherSession(apps: apps, frontID: 1, delta: 1))
        session.moveWindow(1)
        #expect(session.chosenWindow == 1)
        session.moveWindow(1)
        #expect(session.chosenWindow == 0)
        session.move(-1)
        #expect(session.selected.id == 1 && session.chosenWindow == nil)
        session.move(-1)
        #expect(session.selected.id == 3)
        session.moveWindow(1)
        #expect(session.chosenWindow == nil)
    }

    @Test("Removing apps keeps the picked one, and says when none are left")
    func removing() throws {
        var session = try #require(SwitcherSession(apps: apps, frontID: 1, delta: 1))
        let first = session.remove(id: 1)
        #expect(first)
        #expect(session.selected.id == 2)
        let second = session.remove(id: 2)
        #expect(second)
        #expect(session.selected.id == 3)
        let third = session.remove(id: 3)
        #expect(!third)
    }

    @Test("A window that closed while open is no longer chosen")
    func closedWindow() throws {
        var session = try #require(SwitcherSession(apps: apps, frontID: 1, delta: 1))
        session.chooseWindow(1)
        session.setWindowTitles(["d"], for: 2)
        #expect(session.chosenWindow == nil)
    }

    @Test("Last used apps come first, never used ones keep their order")
    func useOrder() {
        var order = AppUseOrder([1, 2])
        order.touch(2)
        order.touch(5)
        #expect(order.sorted([1, 2, 3, 4]) == [2, 1, 3, 4])
    }

    @Test("Stays off while another switcher runs")
    func status() {
        let better = ["com.apple.finder", "pro.bettercmdtab.BetterCmdTab"]
        #expect(SwitcherStatus.decide(isEnabled: false, isTrusted: true, runningBundleIDs: better) == .off)
        #expect(SwitcherStatus.decide(isEnabled: true, isTrusted: true, runningBundleIDs: better) == .otherSwitcher(name: "BetterCmdTab"))
        #expect(SwitcherStatus.decide(isEnabled: true, isTrusted: false, runningBundleIDs: []) == .needsPermission)
        #expect(SwitcherStatus.decide(isEnabled: true, isTrusted: true, runningBundleIDs: []) == .on)
    }
}
