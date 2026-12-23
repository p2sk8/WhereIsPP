import Foundation

public enum SessionResetTimeout: String, CaseIterable, Identifiable, Codable, Sendable {
    case immediately
    case oneMinute
    case threeMinutes
    case fiveMinutes
    case tenMinutes

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .immediately: return "Immediately"
        case .oneMinute: return "1 Minute"
        case .threeMinutes: return "3 Minutes"
        case .fiveMinutes: return "5 Minutes"
        case .tenMinutes: return "10 Minutes"
        }
    }

    public var seconds: TimeInterval {
        switch self {
        case .immediately: return 0
        case .oneMinute: return 60
        case .threeMinutes: return 180
        case .fiveMinutes: return 300
        case .tenMinutes: return 600
        }
    }
}

public enum SessionResetPolicy: Sendable {
    /// Returns `true` when the launcher should clear its previous search/activity and return to the default page.
    public static func shouldReset(
        lastHiddenAt: Date?,
        now: Date = Date(),
        timeout: SessionResetTimeout
    ) -> Bool {
        guard timeout.seconds > 0 else { return true }
        guard let lastHiddenAt else { return true }
        let elapsed = now.timeIntervalSince(lastHiddenAt)
        return elapsed >= timeout.seconds
    }
}
