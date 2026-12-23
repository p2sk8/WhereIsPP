import Foundation

public enum MascotPose: String, CaseIterable, Identifiable, Codable, Sendable {
    case skateboardCruiser
    case keyboardGremlin
    case sideClinger
    case peekingEdge

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .skateboardCruiser: return "Skateboard Cruiser"
        case .keyboardGremlin: return "Keyboard Gremlin"
        case .sideClinger: return "Side Clinger"
        case .peekingEdge: return "Peeking Edge"
        }
    }

    /// Picks a random pose, avoiding immediate repetition when possible.
    public static func randomNext(excluding previous: MascotPose?) -> MascotPose {
        let candidates = allCases.filter { $0 != previous }
        return candidates.randomElement() ?? .peekingEdge
    }
}
