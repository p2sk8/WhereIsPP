import Foundation

public struct AppItem: Identifiable, Hashable, Sendable, Codable {
    public let id: String
    public let name: String
    public let bundleIdentifier: String?
    public let path: String

    public init(name: String, bundleIdentifier: String? = nil, path: String) {
        self.id = path
        self.name = name
        self.bundleIdentifier = bundleIdentifier
        self.path = path
    }

    public var url: URL {
        URL(fileURLWithPath: path)
    }
}

public struct AppUsageRecord: Hashable, Sendable, Codable {
    public var launchCount: Int
    public var lastLaunched: Date

    public init(launchCount: Int = 1, lastLaunched: Date = Date()) {
        self.launchCount = launchCount
        self.lastLaunched = lastLaunched
    }
}

public struct MathResult: Identifiable, Hashable, Sendable {
    public let id: String
    public let expression: String
    public let formattedValue: String
    public let rawValue: String

    public init(expression: String, formattedValue: String, rawValue: String) {
        self.id = "calc:\(expression)"
        self.expression = expression
        self.formattedValue = formattedValue
        self.rawValue = rawValue
    }
}

public struct DictionaryEntry: Identifiable, Hashable, Sendable {
    public let id: String
    public let word: String
    public let phonetic: String?
    public let summary: String
    public let fullDefinition: String

    public init(
        word: String,
        phonetic: String? = nil,
        summary: String,
        fullDefinition: String
    ) {
        self.id = "dict:\(word.lowercased())"
        self.word = word
        self.phonetic = phonetic
        self.summary = summary
        self.fullDefinition = fullDefinition
    }
}

public enum SearchResult: Identifiable, Hashable, Sendable {
    case command(SlashCommandAction)
    case themeOption(AppTheme)
    case agentUsage(AgentUsageLimit)
    case recentSearch(RecentSearchItem)
    case calculator(MathResult)
    case app(AppItem, score: Int)
    case setting(SettingsPaneItem, score: Int)
    case file(FileItem, score: Int)
    case screenshot(ScreenshotItem)
    case dictionary(DictionaryEntry)

    public var id: String {
        switch self {
        case .command(let action):
            return action.id
        case .themeOption(let theme):
            return "theme:\(theme.rawValue)"
        case .agentUsage(let limit):
            return limit.id
        case .recentSearch(let item):
            return item.id
        case .calculator(let result):
            return result.id
        case .app(let app, _):
            return "app:\(app.id)"
        case .setting(let pane, _):
            return "setting:\(pane.id)"
        case .file(let item, _):
            return "file:\(item.id)"
        case .screenshot(let item):
            return "screenshot:\(item.id)"
        case .dictionary(let entry):
            return entry.id
        }
    }
}
