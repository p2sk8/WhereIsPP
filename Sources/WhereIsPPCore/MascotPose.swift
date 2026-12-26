import Foundation

public enum MascotPosition: String, CaseIterable, Identifiable, Hashable, Codable, Sendable {
    case topLeft
    case topCenter
    case topRight
    case leftSide
    case rightSide
    case bottomLeft
    case bottomCenter
    case bottomRight

    public enum Edge: String, CaseIterable, Hashable, Sendable {
        case top
        case left
        case right
        case bottom
    }

    public var id: String { rawValue }

    public var edge: Edge {
        switch self {
        case .topLeft, .topCenter, .topRight: return .top
        case .leftSide: return .left
        case .rightSide: return .right
        case .bottomLeft, .bottomCenter, .bottomRight: return .bottom
        }
    }

    public var isBottom: Bool { edge == .bottom }
    public var isSide: Bool { edge == .left || edge == .right }

    public var displayName: String {
        switch self {
        case .topLeft: return "Top Left"
        case .topCenter: return "Top Middle"
        case .topRight: return "Top Right"
        case .leftSide: return "Left Side"
        case .rightSide: return "Right Side"
        case .bottomLeft: return "Bottom Left"
        case .bottomCenter: return "Bottom Middle"
        case .bottomRight: return "Bottom Right"
        }
    }
}

/// Available room around the launcher card on the active screen, plus the card size.
public struct MascotSpace: Equatable, Sendable {
    public let top: Double
    public let bottom: Double
    public let left: Double
    public let right: Double
    public let cardWidth: Double
    public let cardHeight: Double

    public init(
        top: Double,
        bottom: Double,
        left: Double,
        right: Double,
        cardWidth: Double,
        cardHeight: Double
    ) {
        self.top = top
        self.bottom = bottom
        self.left = left
        self.right = right
        self.cardWidth = cardWidth
        self.cardHeight = cardHeight
    }

    public static let standard = MascotSpace(
        top: 160,
        bottom: 160,
        left: 160,
        right: 160,
        cardWidth: 640,
        cardHeight: 480
    )
}

public enum MascotPose: String, CaseIterable, Identifiable, Codable, Sendable {
    case skateboardCruiser
    case keyboardGremlin
    case sideClinger
    case peekingEdge
    case magnifyingScout
    case sleepyNap
    case coolShades
    case thumbsUp
    case icedCoffee

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .skateboardCruiser: return "Skateboard Cruiser"
        case .keyboardGremlin: return "Keyboard Gremlin"
        case .sideClinger: return "Side Clinger"
        case .peekingEdge: return "Peeking Edge"
        case .magnifyingScout: return "Magnifying Scout"
        case .sleepyNap: return "Sleepy Nap"
        case .coolShades: return "Cool Shades"
        case .thumbsUp: return "Thumbs Up"
        case .icedCoffee: return "Iced Coffee"
        }
    }

    /// Positions around the launcher card that suit this pose.
    public var allowedPositions: [MascotPosition] {
        switch self {
        case .sideClinger:
            return [.leftSide, .rightSide]
        case .peekingEdge:
            return [.topLeft, .topCenter, .topRight, .leftSide, .rightSide, .bottomLeft, .bottomCenter, .bottomRight]
        case .skateboardCruiser, .keyboardGremlin, .magnifyingScout, .sleepyNap, .coolShades, .thumbsUp, .icedCoffee:
            return [.topLeft, .topCenter, .topRight]
        }
    }

    /// True when the pose draws readable text (such as Z letters) that must stay upright even if the character mirrors.
    public var hasNonMirrorableText: Bool {
        self == .sleepyNap
    }

    /// Whether the character body should mirror horizontally at this position so it faces or grips the panel naturally.
    public func isMirrored(at position: MascotPosition) -> Bool {
        switch self {
        case .sideClinger:
            return position == .leftSide
        case .skateboardCruiser:
            return position == .topLeft
        case .magnifyingScout, .sleepyNap, .coolShades, .thumbsUp, .icedCoffee:
            return position == .topRight
        case .keyboardGremlin, .peekingEdge:
            return false
        }
    }

    /// Minimum outer clearance and card dimensions required so the sticker is never cut off.
    public func fits(at position: MascotPosition, in space: MascotSpace) -> Bool {
        guard allowedPositions.contains(position) else { return false }
        switch position.edge {
        case .top:
            return space.top >= 80 && space.cardWidth >= 220
        case .bottom:
            return space.bottom >= 82 && space.cardWidth >= 220
        case .left:
            let minSide: Double = self == .sideClinger ? 56 : 82
            let minCardH: Double = self == .sideClinger ? 100 : 132
            return space.left >= minSide && space.cardHeight >= minCardH
        case .right:
            let minSide: Double = self == .sideClinger ? 56 : 82
            let minCardH: Double = self == .sideClinger ? 100 : 132
            return space.right >= minSide && space.cardHeight >= minCardH
        }
    }

    public func placement(at position: MascotPosition) -> MascotPlacement {
        MascotPlacement(pose: self, position: position)
    }

    /// Picks a random pose, avoiding immediate repetition when possible.
    public static func randomNext(excluding previous: MascotPose?) -> MascotPose {
        let candidates = allCases.filter { $0 != previous }
        return candidates.randomElement() ?? .peekingEdge
    }
}

public struct MascotPlacement: Hashable, Codable, Sendable {
    public let pose: MascotPose
    public let position: MascotPosition

    public init(pose: MascotPose, position: MascotPosition) {
        self.pose = pose
        self.position = position
    }

    public var isMirrored: Bool {
        pose.isMirrored(at: position)
    }

    /// Rotation in degrees needed for an edge-attached pose (e.g. Peeking Edge on sides or bottom).
    public var rotationDegrees: Double {
        guard pose == .peekingEdge else { return 0 }
        switch position.edge {
        case .top: return 0
        case .right: return 90
        case .left: return -90
        case .bottom: return 180
        }
    }

    public static func allValidPlacements() -> [MascotPlacement] {
        MascotPose.allCases.flatMap { pose in
            pose.allowedPositions.map { MascotPlacement(pose: pose, position: $0) }
        }
    }

    public static func fittingPlacements(in space: MascotSpace) -> [MascotPlacement] {
        allValidPlacements().filter { $0.pose.fits(at: $0.position, in: space) }
    }

    public static func randomNext(
        excluding previous: MascotPlacement?,
        in space: MascotSpace = .standard
    ) -> MascotPlacement {
        var generator = SystemRandomNumberGenerator()
        return next(excluding: previous, in: space, using: &generator)
    }

    /// Picks a fitting pose and position, balanced across poses and never repeating the previous placement when another fits.
    public static func next<G: RandomNumberGenerator>(
        excluding previous: MascotPlacement?,
        in space: MascotSpace = .standard,
        using generator: inout G
    ) -> MascotPlacement {
        let fitting = fittingPlacements(in: space)
        guard !fitting.isEmpty else {
            return MascotPlacement(pose: .peekingEdge, position: .topRight)
        }
        guard fitting.count > 1 else {
            return fitting[0]
        }

        let byPose = Dictionary(grouping: fitting, by: \.pose)
        let fittingPoses = MascotPose.allCases.filter { byPose[$0] != nil }

        let poseCandidates: [MascotPose]
        if let prevPose = previous?.pose, fittingPoses.count > 1 {
            poseCandidates = fittingPoses.filter { $0 != prevPose }
        } else {
            poseCandidates = fittingPoses
        }

        let chosenPose = poseCandidates.randomElement(using: &generator) ?? fitting[0].pose
        let posePlacements = byPose[chosenPose] ?? fitting

        let nonRepeating = posePlacements.filter { $0 != previous }
        let differentPosition = nonRepeating.filter { $0.position != previous?.position }

        if let picked = differentPosition.randomElement(using: &generator) {
            return picked
        }
        if let picked = nonRepeating.randomElement(using: &generator) {
            return picked
        }
        return fitting.first(where: { $0 != previous }) ?? fitting[0]
    }

    /// Placement actually shown on screen, switching to Keyboard Gremlin during AI streaming while staying in a valid top spot.
    public static func effectivePlacement(
        for current: MascotPlacement,
        isStreamingAI: Bool,
        in space: MascotSpace = .standard
    ) -> MascotPlacement {
        guard isStreamingAI else { return current }
        if MascotPose.keyboardGremlin.fits(at: current.position, in: space) {
            return MascotPlacement(pose: .keyboardGremlin, position: current.position)
        }
        let fallbackOrder: [MascotPosition] = [.topRight, .topCenter, .topLeft]
        if let topPos = fallbackOrder.first(where: { MascotPose.keyboardGremlin.fits(at: $0, in: space) }) {
            return MascotPlacement(pose: .keyboardGremlin, position: topPos)
        }
        return MascotPlacement(pose: .keyboardGremlin, position: .topRight)
    }
}
