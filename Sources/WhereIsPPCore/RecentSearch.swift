import Foundation

public struct RecentSearchItem: Identifiable, Hashable, Codable, Sendable {
    public let id: String
    public let query: String
    public let subtitle: String
    public let symbolName: String
    public let timestamp: Date

    public init(
        query: String,
        subtitle: String,
        symbolName: String = "clock.arrow.circlepath",
        timestamp: Date = Date()
    ) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        self.id = "recent:\(trimmed.lowercased())"
        self.query = trimmed
        self.subtitle = subtitle
        self.symbolName = symbolName
        self.timestamp = timestamp
    }
}

public final class RecentSearchStore: @unchecked Sendable {
    private let defaults: UserDefaults
    private let key = "com.personal.whereispp.recentSearches.v1"
    private let maxCount: Int
    private let lock = NSLock()

    public init(defaults: UserDefaults = .standard, maxCount: Int = 10) {
        self.defaults = defaults
        self.maxCount = maxCount
    }

    public func loadAll() -> [RecentSearchItem] {
        lock.lock()
        defer { lock.unlock() }
        guard let data = defaults.data(forKey: key),
              let decoded = try? JSONDecoder().decode([RecentSearchItem].self, from: data) else {
            return []
        }
        return decoded.sorted { $0.timestamp > $1.timestamp }
    }

    @discardableResult
    public func record(
        query: String,
        subtitle: String,
        symbolName: String = "clock.arrow.circlepath",
        at date: Date = Date()
    ) -> [RecentSearchItem] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return loadAll() }

        lock.lock()
        defer { lock.unlock() }

        var items: [RecentSearchItem]
        if let data = defaults.data(forKey: key),
           let decoded = try? JSONDecoder().decode([RecentSearchItem].self, from: data) {
            items = decoded
        } else {
            items = []
        }

        let newItem = RecentSearchItem(
            query: trimmed,
            subtitle: subtitle,
            symbolName: symbolName,
            timestamp: date
        )
        items.removeAll { $0.id == newItem.id }
        items.insert(newItem, at: 0)
        if items.count > maxCount {
            items = Array(items.prefix(maxCount))
        }

        if let data = try? JSONEncoder().encode(items) {
            defaults.set(data, forKey: key)
        }
        return items
    }

    public func clear() {
        lock.lock()
        defer { lock.unlock() }
        defaults.removeObject(forKey: key)
    }
}
