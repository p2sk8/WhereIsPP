import Foundation

/// One AI agent limit, such as Claude's 5-hour window.
public struct AgentUsageLimit: Identifiable, Hashable, Sendable {
    public enum Level: Sendable {
        case normal, warning, critical
    }

    public let id: String
    public let provider: AgentUsageProvider
    public let groupName: String?
    /// nil when the provider has no saved data at all.
    public let limitName: String?
    /// Percent used, 0-100. nil means unknown, which is never the same as 0.
    public let percent: Int?
    public let resetsAt: Date?
    public let updatedAt: Date?

    public var title: String {
        groupName ?? provider.displayName
    }

    public var level: Level {
        switch percent ?? 0 {
        case ..<70: return .normal
        case ..<90: return .warning
        default: return .critical
        }
    }

    public var percentText: String {
        percent.map { "\($0)%" } ?? "–"
    }

    public func detail(now: Date = Date()) -> String {
        guard limitName != nil else { return "No data yet. Press ⏎ to open Punpun Me Token" }
        var parts: [String] = []
        if groupName != nil { parts.append(provider.displayName) }
        if let resetsAt {
            let minutes = Self.minutes(from: now, to: resetsAt)
            parts.append(resetsAt <= now ? "Window reset, waiting for new data" : "Resets in \(Self.duration(max(1, minutes)))")
        }
        if let updatedAt {
            let age = Self.minutes(from: updatedAt, to: now)
            if age >= 5 { parts.append("Stale, updated \(Self.duration(age)) ago") }
        }
        return parts.isEmpty ? "No reset time given" : parts.joined(separator: " · ")
    }

    public func copyText(now: Date = Date()) -> String {
        let name = [title, limitName].compactMap { $0 }.joined(separator: " ")
        return "\(name): \(percent.map { "\($0)% used" } ?? "unknown") (\(detail(now: now)))"
    }

    /// Clamped, because converting an out-of-range Double to Int crashes.
    private static func minutes(from start: Date, to end: Date) -> Int {
        Int(min(max(end.timeIntervalSince(start), -1e10), 1e10)) / 60
    }

    private static func duration(_ minutes: Int) -> String {
        let (d, h, m) = (minutes / 1440, minutes % 1440 / 60, minutes % 60)
        if d > 0 { return "\(d)d \(h)h" }
        if h > 0 { return "\(h)h \(m)m" }
        return "\(m)m"
    }
}

public enum AgentUsageProvider: String, CaseIterable, Hashable, Sendable {
    case claude
    case antigravity

    public var displayName: String {
        switch self {
        case .claude: return "Claude"
        case .antigravity: return "Antigravity"
        }
    }

    /// The provider's own Mac app, whose icon stands for it in the footer.
    public var appBundleIdentifier: String {
        switch self {
        case .claude: return "com.anthropic.claudefordesktop"
        case .antigravity: return "com.google.antigravity"
        }
    }

    var fileName: String {
        switch self {
        case .claude: return "claude-usage.json"
        case .antigravity: return "antigravity.json"
        }
    }
}

/// One provider's 5-hour usage, as shown in the footer.
public struct AgentUsageSummaryItem: Identifiable, Hashable, Sendable {
    public let provider: AgentUsageProvider
    /// nil means unknown, which is never the same as 0.
    public let percent: Int?

    public var id: AgentUsageProvider { provider }
    public var percentText: String { percent.map { "\($0)%" } ?? "–" }
}

/// Reads the usage files saved by the Punpun Me Token menu bar app. It only reads local
/// files: no network, no credentials. https://github.com/p2sk8/punpun-me-token
public struct AgentUsageReader: Sendable {
    public static let companionBundleIdentifier = "local.punpun-me-token"
    private let directory: URL

    public init(directory: URL = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent(".punpun-me-token", isDirectory: true)) {
        self.directory = directory
    }

    private struct Snapshot: Decodable {
        struct Group: Decodable {
            let name: String?
            let limits: [Limit]
        }
        struct Limit: Decodable {
            let id: String
            let name: String
            let usedPercent: Double?
            let resetsAt: Date?
        }
        let groups: [Group]
        let updatedAt: Date?
    }

    /// Always returns at least one entry per provider, so missing data is visible.
    public func load(now: Date = Date()) -> [AgentUsageLimit] {
        AgentUsageProvider.allCases.flatMap { provider -> [AgentUsageLimit] in
            let limits = (try? Data(contentsOf: directory.appendingPathComponent(provider.fileName)))
                .flatMap { try? JSONDecoder().decode(Snapshot.self, from: $0) }
                .map { Self.limits(provider, $0, now: now) } ?? []
            guard limits.isEmpty else { return limits }
            return [AgentUsageLimit(id: "usage:\(provider.rawValue)", provider: provider, groupName: nil,
                                    limitName: nil, percent: nil, resetsAt: nil, updatedAt: nil)]
        }
    }

    /// Each provider's 5-hour usage. Antigravity has one 5-hour limit per model group, so the highest is used.
    /// Empty when Punpun Me Token has never saved anything.
    public static func summary(_ limits: [AgentUsageLimit]) -> [AgentUsageSummaryItem] {
        guard limits.contains(where: { $0.limitName != nil }) else { return [] }
        return AgentUsageProvider.allCases.map { provider in
            let percent = limits
                .filter { $0.provider == provider && $0.limitName == "5-hour" }
                .compactMap(\.percent)
                .max()
            return AgentUsageSummaryItem(provider: provider, percent: percent)
        }
    }

    private static func limits(_ provider: AgentUsageProvider, _ snapshot: Snapshot, now: Date) -> [AgentUsageLimit] {
        snapshot.groups.flatMap { group in
            group.limits.map { limit in
                let expired = limit.resetsAt.map { $0 <= now } ?? false
                return AgentUsageLimit(
                    id: "usage:\(provider.rawValue):\(limit.id)",
                    provider: provider,
                    groupName: group.name,
                    limitName: limit.name,
                    percent: expired ? nil : limit.usedPercent.map { Int(min(max($0, 0), 100).rounded()) },
                    resetsAt: limit.resetsAt,
                    updatedAt: snapshot.updatedAt
                )
            }
        }
    }
}
