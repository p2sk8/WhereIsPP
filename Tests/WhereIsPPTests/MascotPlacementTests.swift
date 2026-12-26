import Foundation
import Testing
@testable import WhereIsPPCore

private struct SeededGenerator: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return state
    }
}

@Suite("MascotPlacement")
struct MascotPlacementTests {
    @Test("Each pose only allows positions that suit it")
    func allowedPositionsPerPose() {
        #expect(MascotPose.sideClinger.allowedPositions == [.leftSide, .rightSide])
        #expect(Set(MascotPose.peekingEdge.allowedPositions) == Set(MascotPosition.allCases))

        let topOnlyPoses: [MascotPose] = [
            .skateboardCruiser, .keyboardGremlin, .magnifyingScout,
            .sleepyNap, .coolShades, .thumbsUp, .icedCoffee
        ]
        for pose in topOnlyPoses {
            #expect(pose.allowedPositions == [.topLeft, .topCenter, .topRight])
        }
    }

    @Test("Mirroring matches orientation and flags Sleepy Nap for upright Z text")
    func mirroringRules() {
        #expect(MascotPose.sideClinger.isMirrored(at: .leftSide))
        #expect(!MascotPose.sideClinger.isMirrored(at: .rightSide))
        #expect(MascotPose.skateboardCruiser.isMirrored(at: .topLeft))
        #expect(!MascotPose.skateboardCruiser.isMirrored(at: .topRight))
        #expect(MascotPose.sleepyNap.hasNonMirrorableText)
        #expect(MascotPose.sleepyNap.isMirrored(at: .topRight))
        #expect(!MascotPose.sleepyNap.isMirrored(at: .topLeft))
        #expect(!MascotPose.peekingEdge.isMirrored(at: .bottomCenter))
    }

    @Test("Peeking Edge rotates cleanly for each edge while other poses stay upright")
    func edgeRotations() {
        #expect(MascotPlacement(pose: .peekingEdge, position: .topCenter).rotationDegrees == 0)
        #expect(MascotPlacement(pose: .peekingEdge, position: .rightSide).rotationDegrees == 90)
        #expect(MascotPlacement(pose: .peekingEdge, position: .leftSide).rotationDegrees == -90)
        #expect(MascotPlacement(pose: .peekingEdge, position: .bottomCenter).rotationDegrees == 180)
        #expect(MascotPlacement(pose: .sideClinger, position: .leftSide).rotationDegrees == 0)
    }

    @Test("Random selection never repeats the same pose and position twice in a row")
    func noConsecutiveRepeats() {
        var rng = SeededGenerator(state: 42)
        var previous: MascotPlacement?
        var seenPositions = Set<MascotPosition>()
        var seenPoses = Set<MascotPose>()

        for _ in 0..<200 {
            let next = MascotPlacement.next(excluding: previous, in: .standard, using: &rng)
            if let previous {
                #expect(next != previous)
                #expect(next.pose != previous.pose)
            }
            seenPositions.insert(next.position)
            seenPoses.insert(next.pose)
            previous = next
        }

        #expect(seenPoses == Set(MascotPose.allCases))
        #expect(seenPositions == Set(MascotPosition.allCases))
    }

    @Test("Positions that do not fit the screen or card are skipped")
    func skipsPositionsThatDoNotFit() {
        let noBottomSpace = MascotSpace(top: 120, bottom: 30, left: 120, right: 120, cardWidth: 640, cardHeight: 460)
        let fittingNoBottom = MascotPlacement.fittingPlacements(in: noBottomSpace)
        #expect(fittingNoBottom.allSatisfy { !$0.position.isBottom })

        let shortCard = MascotSpace(top: 120, bottom: 120, left: 120, right: 120, cardWidth: 640, cardHeight: 56)
        let fittingShort = MascotPlacement.fittingPlacements(in: shortCard)
        #expect(fittingShort.allSatisfy { !$0.position.isSide })

        let narrowScreen = MascotSpace(top: 120, bottom: 20, left: 20, right: 20, cardWidth: 640, cardHeight: 460)
        let fittingNarrow = MascotPlacement.fittingPlacements(in: narrowScreen)
        #expect(!fittingNarrow.isEmpty)
        #expect(fittingNarrow.allSatisfy { $0.position.edge == .top })

        var rng = SeededGenerator(state: 7)
        var prev: MascotPlacement?
        for _ in 0..<40 {
            let next = MascotPlacement.next(excluding: prev, in: narrowScreen, using: &rng)
            #expect(next.position.edge == .top)
            if let prev { #expect(next != prev) }
            prev = next
        }
    }

    @Test("Streaming AI keeps a top position or moves to a valid top spot")
    func streamingAIPlacement() {
        let topLeft = MascotPlacement(pose: .icedCoffee, position: .topLeft)
        let streamingTopLeft = MascotPlacement.effectivePlacement(for: topLeft, isStreamingAI: true, in: .standard)
        #expect(streamingTopLeft == MascotPlacement(pose: .keyboardGremlin, position: .topLeft))

        let bottom = MascotPlacement(pose: .peekingEdge, position: .bottomCenter)
        let streamingFromBottom = MascotPlacement.effectivePlacement(for: bottom, isStreamingAI: true, in: .standard)
        #expect(streamingFromBottom == MascotPlacement(pose: .keyboardGremlin, position: .topRight))
    }
}
