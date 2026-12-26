import Foundation

/// Decides which keys belong to the app switcher. It is separate from the code that listens to the
/// keyboard, so every rule can be tested without real key presses.
public struct SwitcherKeys: Sendable {
    public enum Event: Equatable, Sendable {
        case keyDown(code: Int, isRepeat: Bool)
        case keyUp(code: Int)
        case modifiersChanged
    }

    public struct Modifiers: OptionSet, Sendable {
        public let rawValue: Int
        public init(rawValue: Int) { self.rawValue = rawValue }
        public static let command = Modifiers(rawValue: 1)
        public static let shift = Modifiers(rawValue: 2)
        public static let option = Modifiers(rawValue: 4)
        public static let control = Modifiers(rawValue: 8)
    }

    public enum Action: Equatable, Sendable {
        case begin(delta: Int)
        case move(delta: Int)
        case moveWindow(delta: Int)
        case toggleHidden
        case quit
        case commit
        case cancel
    }

    public struct Decision: Equatable, Sendable {
        public var action: Action?
        /// True when the front app must not get this key.
        public var swallow: Bool
    }

    /// Key positions, the same numbers as Carbon's `kVK_` names.
    public enum Key {
        public static let tab = 48, returnKey = 36, keypadEnter = 76, escape = 53
        public static let left = 123, right = 124, down = 125, up = 126
        public static let h = 4, q = 12
    }

    public private(set) var isActive = false
    /// Keys the switcher took. Their key up must be taken too, or the front app sees half a key press.
    private var takenKeys: Set<Int> = []

    public init() {}

    public mutating func handle(_ event: Event, modifiers: Modifiers) -> Decision {
        switch event {
        case .modifiersChanged:
            // Modifier changes always go on to the front app, so Command never looks stuck there.
            guard isActive, !modifiers.contains(.command) else { return Decision(action: nil, swallow: false) }
            isActive = false
            return Decision(action: .commit, swallow: false)

        case .keyUp(let code):
            return Decision(action: nil, swallow: takenKeys.remove(code) != nil)

        case .keyDown(let code, let isRepeat):
            guard isActive else {
                // A key held from before the switcher closed stays with the switcher until released
                if isRepeat, takenKeys.contains(code) { return Decision(action: nil, swallow: true) }
                takenKeys.remove(code)
                guard code == Key.tab, modifiers.contains(.command),
                      modifiers.isDisjoint(with: [.option, .control]) else {
                    return Decision(action: nil, swallow: false)
                }
                isActive = true
                takenKeys.insert(code)
                return Decision(action: .begin(delta: modifiers.contains(.shift) ? -1 : 1), swallow: true)
            }
            takenKeys.insert(code)
            return Decision(action: activeAction(code, isRepeat: isRepeat, modifiers: modifiers), swallow: true)
        }
    }

    /// Ends the session from outside, for example after a click.
    public mutating func reset() {
        isActive = false
    }

    private mutating func activeAction(_ code: Int, isRepeat: Bool, modifiers: Modifiers) -> Action? {
        switch code {
        case Key.tab: return .move(delta: modifiers.contains(.shift) ? -1 : 1)
        case Key.right: return .move(delta: 1)
        case Key.left: return .move(delta: -1)
        case Key.down: return .moveWindow(delta: 1)
        case Key.up: return .moveWindow(delta: -1)
        // Holding H or Q must not hide or quit again and again
        case Key.h: return isRepeat ? nil : .toggleHidden
        case Key.q: return isRepeat ? nil : .quit
        case Key.returnKey, Key.keypadEnter:
            isActive = false
            return .commit
        case Key.escape:
            isActive = false
            return .cancel
        default: return nil
        }
    }
}
