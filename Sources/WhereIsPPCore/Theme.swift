import Foundation

public enum AppTheme: String, CaseIterable, Identifiable, Codable, Sendable {
    case nativeGlass
    case p2sk8Cobalt
    case catppuccinMocha
    case retroTerminal

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .nativeGlass: return "Native Glass"
        case .p2sk8Cobalt: return "P2SK8 Cobalt"
        case .catppuccinMocha: return "Catppuccin Mocha"
        case .retroTerminal: return "Retro Terminal"
        }
    }

    public var subtitle: String {
        switch self {
        case .nativeGlass: return "Translucent macOS glass (follows Light & Dark)"
        case .p2sk8Cobalt: return "Cobalt blueprint glass with magenta & coral accents"
        case .catppuccinMocha: return "Warm dark slate with lavender & peach accents"
        case .retroTerminal: return "Obsidian CRT with phosphor green monospace"
        }
    }

    public var keywords: [String] {
        switch self {
        case .nativeGlass: return ["native", "glass", "default", "system", "light"]
        case .p2sk8Cobalt: return ["p2sk8", "cobalt", "blue", "wallpaper", "magenta", "pink", "skate"]
        case .catppuccinMocha: return ["catppuccin", "mocha", "pastel", "lavender", "dark"]
        case .retroTerminal: return ["retro", "terminal", "hacker", "green", "crt", "mono"]
        }
    }

    public static func matching(_ query: String) -> [AppTheme] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !trimmed.isEmpty else { return allCases }
        return allCases.filter { theme in
            theme.displayName.lowercased().contains(trimmed)
                || theme.keywords.contains(where: { $0.contains(trimmed) })
        }
    }
}
