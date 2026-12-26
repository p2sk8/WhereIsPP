import SwiftUI
import WhereIsPPCore

struct MascotView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let pose: MascotPose
    let mirrored: Bool
    let isStreamingAI: Bool
    let isVisible: Bool

    init(
        pose: MascotPose,
        mirrored: Bool = false,
        isStreamingAI: Bool,
        isVisible: Bool
    ) {
        self.pose = pose
        self.mirrored = mirrored
        self.isStreamingAI = isStreamingAI
        self.isVisible = isVisible
    }

    private var activePose: MascotPose {
        isStreamingAI ? .keyboardGremlin : pose
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !isVisible || reduceMotion)) { timeline in
            let t = reduceMotion ? 0.0 : timeline.date.timeIntervalSinceReferenceDate
            Canvas { context, size in
                if mirrored && !activePose.hasNonMirrorableText {
                    context.translateBy(x: size.width, y: 0)
                    context.scaleBy(x: -1, y: 1)
                }
                switch activePose {
                case .skateboardCruiser:
                    drawSkateboardCruiser(in: &context, size: size, t: t)
                case .keyboardGremlin:
                    drawKeyboardGremlin(in: &context, size: size, t: t, fast: isStreamingAI)
                case .sideClinger:
                    drawSideClinger(in: &context, size: size, t: t)
                case .peekingEdge:
                    drawPeekingEdge(in: &context, size: size, t: t)
                case .magnifyingScout:
                    drawMagnifyingScout(in: &context, size: size, t: t)
                case .sleepyNap:
                    drawSleepyNap(in: &context, size: size, t: t, mirrored: mirrored)
                case .coolShades:
                    drawCoolShades(in: &context, size: size, t: t)
                case .thumbsUp:
                    drawThumbsUp(in: &context, size: size, t: t)
                case .icedCoffee:
                    drawIcedCoffee(in: &context, size: size, t: t)
                }
            }
            .shadow(color: Color(red: 0.02, green: 0.04, blue: 0.16, opacity: 0.55), radius: 3.5, x: 0, y: 2.5)
        }
        .allowsHitTesting(false)
    }

    // MARK: - Shared Palette (Matches P2SK8 Wallpaper Character)

    private var stickerWhite: Color { Color(red: 0.96, green: 0.97, blue: 1.0) }
    private var faceFill: Color { Color(red: 0.95, green: 0.96, blue: 1.0) }
    private var inkBlue: Color { Color(red: 0.07, green: 0.13, blue: 0.54) }
    private var cobaltPants: Color { Color(red: 0.08, green: 0.18, blue: 0.72) }
    private var hairDark: Color { Color(red: 0.07, green: 0.09, blue: 0.16) }
    private var teeDark: Color { Color(red: 0.11, green: 0.14, blue: 0.24) }
    private var coralDeck: Color { Color(red: 0.91, green: 0.36, blue: 0.25) }
    private var keyBlue: Color { Color(red: 0.11, green: 0.21, blue: 0.72) }
    private var sparkleIce: Color { Color(red: 0.78, green: 0.89, blue: 1.0) }
    private var coffeeDark: Color { Color(red: 0.45, green: 0.27, blue: 0.17) }
    private var coffeeCream: Color { Color(red: 0.85, green: 0.72, blue: 0.58) }

    private func isBlinking(at t: Double) -> Bool {
        let cycle = t.truncatingRemainder(dividingBy: 4.1)
        return cycle > 3.92
    }

    // MARK: - Pose 1: Skateboard Cruiser

    private func drawSkateboardCruiser(in ctx: inout GraphicsContext, size: CGSize, t: Double) {
        let phase = sin(t * 2.3)
        let slideX = CGFloat(phase) * 9.0
        let tiltAngle = Angle.degrees(phase * -2.6)
        let blink = isBlinking(at: t)

        ctx.drawLayer { layer in
            layer.translateBy(x: slideX + 10, y: 4)
            layer.translateBy(x: 56, y: 74)
            layer.rotate(by: tiltAngle)
            layer.translateBy(x: -56, y: -74)

            // Subtle speed lines behind
            var speedPath = Path()
            speedPath.move(to: CGPoint(x: 92, y: 69))
            speedPath.addLine(to: CGPoint(x: 105, y: 69))
            speedPath.move(to: CGPoint(x: 96, y: 73.5))
            speedPath.addLine(to: CGPoint(x: 107, y: 73.5))
            layer.stroke(speedPath, with: .color(sparkleIce.opacity(0.65)), style: StrokeStyle(lineWidth: 1.5, lineCap: .round))

            // White die-cut sticker outline
            let outlineStyle = StrokeStyle(lineWidth: 6.5, lineCap: .round, lineJoin: .round)
            let deckRect = CGRect(x: 24, y: 65, width: 64, height: 8)
            let deckPath = Path(roundedRect: deckRect, cornerRadius: 4)
            let torsoPath = Path(roundedRect: CGRect(x: 43, y: 35, width: 25, height: 17), cornerRadius: 4.5)
            let headPath = Path(ellipseIn: CGRect(x: 41.5, y: 9.5, width: 28, height: 23.5))
            let hairPath = curlyHairPath(centerX: 55.5, topY: 2.5, scale: 0.92)
            let legsPath = skateLegsPath()

            var armsPath = Path()
            armsPath.move(to: CGPoint(x: 43, y: 40))
            armsPath.addLine(to: CGPoint(x: 31, y: 35))
            armsPath.move(to: CGPoint(x: 68, y: 40))
            armsPath.addLine(to: CGPoint(x: 80, y: 36))

            for p in [deckPath, legsPath, torsoPath, headPath, hairPath, armsPath] {
                layer.stroke(p, with: .color(stickerWhite), style: outlineStyle)
                layer.fill(p, with: .color(stickerWhite))
            }

            // Skateboard wheels
            let leftWheel = Path(ellipseIn: CGRect(x: 34, y: 72.5, width: 7.2, height: 7.2))
            let rightWheel = Path(ellipseIn: CGRect(x: 70, y: 72.5, width: 7.2, height: 7.2))
            for wheel in [leftWheel, rightWheel] {
                layer.fill(wheel, with: .color(inkBlue))
                layer.stroke(wheel, with: .color(stickerWhite), lineWidth: 1.2)
            }

            // Coral skateboard deck + halftone dots
            layer.fill(deckPath, with: .color(coralDeck))
            drawHalftoneDots(in: &layer, rect: deckRect.insetBy(dx: 4, dy: 2), step: 4.2, color: stickerWhite.opacity(0.45), radius: 0.75)
            layer.stroke(deckPath, with: .color(inkBlue), lineWidth: 1.5)

            // Cobalt pants + sneakers
            layer.fill(legsPath, with: .color(cobaltPants))
            layer.stroke(legsPath, with: .color(inkBlue), style: StrokeStyle(lineWidth: 1.4, lineJoin: .round))
            layer.fill(Path(ellipseIn: CGRect(x: 37.5, y: 62.5, width: 11.5, height: 5.5)), with: .color(hairDark))
            layer.fill(Path(ellipseIn: CGRect(x: 64.5, y: 62.5, width: 11.5, height: 5.5)), with: .color(hairDark))

            // Balance arms
            layer.stroke(armsPath, with: .color(faceFill), style: StrokeStyle(lineWidth: 4.8, lineCap: .round))
            layer.stroke(armsPath, with: .color(inkBlue), style: StrokeStyle(lineWidth: 1.3, lineCap: .round))

            // Dark tee + halftone dots + drawstring
            layer.fill(torsoPath, with: .color(teeDark))
            drawHalftoneDots(in: &layer, rect: CGRect(x: 45, y: 37, width: 21, height: 13), step: 3.5, color: .black.opacity(0.45), radius: 0.8)
            layer.stroke(torsoPath, with: .color(inkBlue), lineWidth: 1.4)

            var stringPath = Path()
            stringPath.move(to: CGPoint(x: 55.5, y: 52))
            stringPath.addLine(to: CGPoint(x: 53.5, y: 56))
            stringPath.move(to: CGPoint(x: 55.5, y: 52))
            stringPath.addLine(to: CGPoint(x: 57.5, y: 56))
            layer.stroke(stringPath, with: .color(stickerWhite), style: StrokeStyle(lineWidth: 1.1, lineCap: .round))

            // Head, hair, glasses, eyes, mouth
            drawHead(
                in: &layer,
                center: CGPoint(x: 55.5, y: 21.5),
                scale: 0.92,
                pupilOffset: CGPoint(x: -1.1, y: 0.4),
                blink: blink,
                deadpan: true,
                smiling: false
            )
        }
    }

    private func skateLegsPath() -> Path {
        var p = Path()
        p.move(to: CGPoint(x: 46, y: 51))
        p.addLine(to: CGPoint(x: 40, y: 65))
        p.addLine(to: CGPoint(x: 48, y: 65))
        p.addLine(to: CGPoint(x: 53, y: 55))
        p.addLine(to: CGPoint(x: 59, y: 55))
        p.addLine(to: CGPoint(x: 65, y: 65))
        p.addLine(to: CGPoint(x: 73, y: 65))
        p.addLine(to: CGPoint(x: 66, y: 51))
        p.closeSubpath()
        return p
    }

    // MARK: - Pose 2: Keyboard Gremlin

    private func drawKeyboardGremlin(in ctx: inout GraphicsContext, size: CGSize, t: Double, fast: Bool) {
        let speed = fast ? 17.0 : 12.0
        let bobY = CGFloat(sin(t * (fast ? 8.0 : 3.2))) * 1.6
        let leftPawY = CGFloat(sin(t * speed)) * 2.4
        let rightPawY = CGFloat(sin(t * speed + .pi)) * 2.4
        let blink = !fast && isBlinking(at: t)

        ctx.drawLayer { layer in
            layer.translateBy(x: 4, y: 6)

            // Subtle rising sticker-white / periwinkle typing sparkles
            drawRisingSparkle(in: &layer, origin: CGPoint(x: 18, y: 28), t: t, phaseOffset: 0.0, color: stickerWhite)
            drawRisingSparkle(in: &layer, origin: CGPoint(x: 108, y: 24), t: t, phaseOffset: 0.35, color: sparkleIce)
            drawRisingSparkle(in: &layer, origin: CGPoint(x: 96, y: 15), t: t, phaseOffset: 0.70, color: stickerWhite)

            let outlineStyle = StrokeStyle(lineWidth: 6.5, lineCap: .round, lineJoin: .round)
            let kbRect = CGRect(x: 24, y: 53, width: 78, height: 16)
            let kbPath = Path(roundedRect: kbRect, cornerRadius: 4.5)
            let headCenter = CGPoint(x: 63, y: 31 + bobY)
            let headPath = Path(ellipseIn: CGRect(x: headCenter.x - 16, y: headCenter.y - 13, width: 32, height: 26))
            let hairPath = curlyHairPath(centerX: headCenter.x, topY: headCenter.y - 21, scale: 1.0)
            var shoulderPath = Path()
            shoulderPath.move(to: CGPoint(x: 43, y: 54))
            shoulderPath.addQuadCurve(to: CGPoint(x: 83, y: 54), control: CGPoint(x: 63, y: 39))
            shoulderPath.closeSubpath()

            for p in [shoulderPath, headPath, hairPath, kbPath] {
                layer.stroke(p, with: .color(stickerWhite), style: outlineStyle)
                layer.fill(p, with: .color(stickerWhite))
            }

            // Shoulders
            layer.fill(shoulderPath, with: .color(teeDark))
            layer.stroke(shoulderPath, with: .color(inkBlue), lineWidth: 1.5)

            // Head focused on keyboard
            drawHead(
                in: &layer,
                center: headCenter,
                scale: 1.0,
                pupilOffset: CGPoint(x: 0.3, y: 1.3),
                blink: blink,
                deadpan: !fast,
                smiling: fast
            )

            // Horizontal mechanical keyboard
            layer.fill(kbPath, with: .color(stickerWhite))
            layer.stroke(kbPath, with: .color(inkBlue), lineWidth: 1.7)

            // Keycaps
            for i in 0..<7 {
                let kx = 29.0 + Double(i) * 9.6
                let kw = (i == 6) ? 11.0 : 7.4
                let kColor: Color = (i == 0 || i == 6) ? sparkleIce : keyBlue
                layer.fill(Path(roundedRect: CGRect(x: kx, y: 56.5, width: kw, height: 4.0), cornerRadius: 1), with: .color(kColor))
            }
            layer.fill(Path(roundedRect: CGRect(x: 29, y: 62.2, width: 12, height: 4.0), cornerRadius: 1), with: .color(inkBlue))
            layer.fill(Path(roundedRect: CGRect(x: 43, y: 62.2, width: 37, height: 4.0), cornerRadius: 1), with: .color(keyBlue))
            layer.fill(Path(roundedRect: CGRect(x: 82, y: 62.2, width: 15, height: 4.0), cornerRadius: 1), with: .color(inkBlue))

            // Tapping hands
            let leftHand = Path(ellipseIn: CGRect(x: 41, y: 52.5 + leftPawY, width: 11, height: 7.2))
            let rightHand = Path(ellipseIn: CGRect(x: 74, y: 52.5 + rightPawY, width: 11, height: 7.2))
            for hand in [leftHand, rightHand] {
                layer.fill(hand, with: .color(stickerWhite))
                layer.stroke(hand, with: .color(inkBlue), lineWidth: 1.6)
            }
        }
    }

    // MARK: - Pose 3: Side Clinger

    private func drawSideClinger(in ctx: inout GraphicsContext, size: CGSize, t: Double) {
        let swingDeg = sin(t * 2.2) * 3.8
        let peekX = CGFloat(sin(t * 2.4)) * 1.8
        let blink = isBlinking(at: t)

        ctx.drawLayer { layer in
            layer.translateBy(x: 2, y: 4)
            layer.translateBy(x: 12, y: 24)
            layer.rotate(by: .degrees(swingDeg))
            layer.translateBy(x: -12, y: -24)

            let outlineStyle = StrokeStyle(lineWidth: 6.0, lineCap: .round, lineJoin: .round)
            let headCenter = CGPoint(x: 29 + peekX, y: 26)
            let headPath = Path(ellipseIn: CGRect(x: headCenter.x - 14.5, y: headCenter.y - 12.5, width: 29, height: 25))
            let hairPath = curlyHairPath(centerX: headCenter.x, topY: headCenter.y - 20, scale: 0.92)
            let teePath = Path(roundedRect: CGRect(x: 16, y: 38, width: 22, height: 19), cornerRadius: 4.5)
            let legsPath = clingerLegsPath()
            let leftShoe = Path(ellipseIn: CGRect(x: 15.5, y: 74, width: 11, height: 6.5))
            let rightShoe = Path(ellipseIn: CGRect(x: 28.5, y: 72, width: 11, height: 6.5))

            for p in [legsPath, leftShoe, rightShoe, teePath, headPath, hairPath] {
                layer.stroke(p, with: .color(stickerWhite), style: outlineStyle)
                layer.fill(p, with: .color(stickerWhite))
            }

            // Pants & sneakers
            layer.fill(legsPath, with: .color(cobaltPants))
            layer.stroke(legsPath, with: .color(inkBlue), lineWidth: 1.4)
            layer.fill(leftShoe, with: .color(hairDark))
            layer.fill(rightShoe, with: .color(hairDark))

            // Tee
            layer.fill(teePath, with: .color(teeDark))
            drawHalftoneDots(in: &layer, rect: CGRect(x: 18, y: 40, width: 18, height: 15), step: 3.5, color: .black.opacity(0.45), radius: 0.8)
            layer.stroke(teePath, with: .color(inkBlue), lineWidth: 1.4)

            // Head peeking left toward launcher content
            drawHead(
                in: &layer,
                center: headCenter,
                scale: 0.92,
                pupilOffset: CGPoint(x: -1.8, y: 0.3),
                blink: blink,
                deadpan: true,
                smiling: false
            )

            // Gripping paws on left edge of mascot (resting on launcher border)
            let paw1 = Path(ellipseIn: CGRect(x: 6.5, y: 29, width: 8.5, height: 10))
            let paw2 = Path(ellipseIn: CGRect(x: 6.5, y: 46, width: 8.5, height: 9.5))
            for paw in [paw1, paw2] {
                layer.fill(paw, with: .color(stickerWhite))
                layer.stroke(paw, with: .color(inkBlue), lineWidth: 1.6)
            }
        }
    }

    private func clingerLegsPath() -> Path {
        var p = Path()
        p.move(to: CGPoint(x: 18, y: 56))
        p.addLine(to: CGPoint(x: 16, y: 76))
        p.addLine(to: CGPoint(x: 25, y: 76))
        p.addLine(to: CGPoint(x: 26, y: 63))
        p.addLine(to: CGPoint(x: 29, y: 63))
        p.addLine(to: CGPoint(x: 31, y: 75))
        p.addLine(to: CGPoint(x: 39, y: 74))
        p.addLine(to: CGPoint(x: 36, y: 56))
        p.closeSubpath()
        return p
    }

    // MARK: - Pose 4: Peeking Edge

    private func drawPeekingEdge(in ctx: inout GraphicsContext, size: CGSize, t: Double) {
        let bobY = CGFloat(sin(t * 2.5)) * 2.0
        let boardTilt = Angle.degrees(-10.0 + sin(t * 1.9) * 3.2)
        let blink = isBlinking(at: t)

        ctx.drawLayer { layer in
            layer.translateBy(x: 6, y: 8 + bobY)

            let outlineStyle = StrokeStyle(lineWidth: 6.0, lineCap: .round, lineJoin: .round)

            // Coral skateboard tucked on left
            layer.drawLayer { boardLayer in
                boardLayer.translateBy(x: 17, y: 50)
                boardLayer.rotate(by: boardTilt)
                boardLayer.translateBy(x: -17, y: -50)

                let rect = CGRect(x: 9, y: 20, width: 15, height: 44)
                let path = Path(roundedRect: rect, cornerRadius: 7.5)
                boardLayer.stroke(path, with: .color(stickerWhite), style: StrokeStyle(lineWidth: 5.5, lineJoin: .round))
                boardLayer.fill(path, with: .color(coralDeck))
                drawHalftoneDots(in: &boardLayer, rect: rect.insetBy(dx: 2.5, dy: 4), step: 3.6, color: stickerWhite.opacity(0.45), radius: 0.7)
                boardLayer.stroke(path, with: .color(inkBlue), lineWidth: 1.5)
            }

            // Mini mechanical keyboard tucked on right
            layer.drawLayer { kbLayer in
                kbLayer.translateBy(x: 92, y: 46)
                kbLayer.rotate(by: .degrees(14))
                kbLayer.translateBy(x: -92, y: -46)

                let rect = CGRect(x: 82, y: 29, width: 19, height: 30)
                let path = Path(roundedRect: rect, cornerRadius: 3)
                kbLayer.stroke(path, with: .color(stickerWhite), style: StrokeStyle(lineWidth: 5, lineJoin: .round))
                kbLayer.fill(path, with: .color(stickerWhite))
                kbLayer.stroke(path, with: .color(inkBlue), lineWidth: 1.5)
                for row in 0..<4 {
                    for col in 0..<2 {
                        let kr = CGRect(x: 85.5 + Double(col) * 6.0, y: 33.0 + Double(row) * 5.6, width: 4.5, height: 3.8)
                        kbLayer.fill(Path(roundedRect: kr, cornerRadius: 0.8), with: .color(keyBlue))
                    }
                }
            }

            // Main character silhouette
            let torsoPath = Path(roundedRect: CGRect(x: 36, y: 49, width: 34, height: 21), cornerRadius: 5)
            let headCenter = CGPoint(x: 53, y: 35)
            let headPath = Path(ellipseIn: CGRect(x: headCenter.x - 16, y: headCenter.y - 13.5, width: 32, height: 27))
            let hairPath = curlyHairPath(centerX: headCenter.x, topY: headCenter.y - 21.5, scale: 1.0)

            for p in [torsoPath, headPath, hairPath] {
                layer.stroke(p, with: .color(stickerWhite), style: outlineStyle)
                layer.fill(p, with: .color(stickerWhite))
            }

            // Tee
            layer.fill(torsoPath, with: .color(teeDark))
            drawHalftoneDots(in: &layer, rect: CGRect(x: 38, y: 51, width: 30, height: 17), step: 3.6, color: .black.opacity(0.45), radius: 0.8)
            layer.stroke(torsoPath, with: .color(inkBlue), lineWidth: 1.5)

            // Head
            drawHead(
                in: &layer,
                center: headCenter,
                scale: 1.0,
                pupilOffset: .zero,
                blink: blink,
                deadpan: true,
                smiling: false
            )

            // Resting hands on bar top edge
            let leftHand = Path(ellipseIn: CGRect(x: 34, y: 63, width: 10.5, height: 7.4))
            let rightHand = Path(ellipseIn: CGRect(x: 61, y: 63, width: 10.5, height: 7.4))
            for hand in [leftHand, rightHand] {
                layer.fill(hand, with: .color(stickerWhite))
                layer.stroke(hand, with: .color(inkBlue), lineWidth: 1.6)
            }
        }
    }

    // MARK: - Pose 5: Magnifying Scout

    private func drawMagnifyingScout(in ctx: inout GraphicsContext, size: CGSize, t: Double) {
        let bobY = CGFloat(sin(t * 2.4)) * 1.4
        let sweepDeg = sin(t * 2.4) * 7.5
        let blink = isBlinking(at: t)

        ctx.drawLayer { layer in
            layer.translateBy(x: 4, y: 6 + bobY)

            let outlineStyle = StrokeStyle(lineWidth: 6.0, lineCap: .round, lineJoin: .round)

            // Character silhouette
            let torsoPath = Path(roundedRect: CGRect(x: 27, y: 49, width: 34, height: 21), cornerRadius: 5)
            let headCenter = CGPoint(x: 44, y: 34)
            let headPath = Path(ellipseIn: CGRect(x: headCenter.x - 16, y: headCenter.y - 13.5, width: 32, height: 27))
            let hairPath = curlyHairPath(centerX: headCenter.x, topY: headCenter.y - 21.5, scale: 1.0)
            let leftHand = Path(ellipseIn: CGRect(x: 24, y: 63, width: 10.5, height: 7.4))

            for p in [torsoPath, headPath, hairPath, leftHand] {
                layer.stroke(p, with: .color(stickerWhite), style: outlineStyle)
                layer.fill(p, with: .color(stickerWhite))
            }

            // Tee + halftone dots
            layer.fill(torsoPath, with: .color(teeDark))
            drawHalftoneDots(in: &layer, rect: CGRect(x: 29, y: 51, width: 30, height: 17), step: 3.6, color: .black.opacity(0.45), radius: 0.8)
            layer.stroke(torsoPath, with: .color(inkBlue), lineWidth: 1.5)

            // Left resting hand
            layer.fill(leftHand, with: .color(stickerWhite))
            layer.stroke(leftHand, with: .color(inkBlue), lineWidth: 1.6)

            // Head looking curiously toward the magnifying glass
            drawHead(
                in: &layer,
                center: headCenter,
                scale: 1.0,
                pupilOffset: CGPoint(x: 1.8, y: 0.3),
                blink: blink,
                deadpan: true,
                smiling: false
            )

            // Sweeping magnifying glass + gripping hand
            layer.drawLayer { glassLayer in
                glassLayer.translateBy(x: 65, y: 60)
                glassLayer.rotate(by: .degrees(sweepDeg))
                glassLayer.translateBy(x: -65, y: -60)

                let lensCenter = CGPoint(x: 88, y: 39)
                let lensRadius: CGFloat = 13.5
                let lensOuter = Path(ellipseIn: CGRect(x: lensCenter.x - lensRadius, y: lensCenter.y - lensRadius, width: lensRadius * 2, height: lensRadius * 2))
                var handlePath = Path()
                handlePath.move(to: CGPoint(x: 78.5, y: 49))
                handlePath.addLine(to: CGPoint(x: 66, y: 63.5))
                let rightHand = Path(ellipseIn: CGRect(x: 62, y: 55.5, width: 10.5, height: 8.2))

                // White die-cut halo around magnifying glass & hand
                glassLayer.stroke(handlePath, with: .color(stickerWhite), style: StrokeStyle(lineWidth: 11.0, lineCap: .round))
                glassLayer.stroke(lensOuter, with: .color(stickerWhite), style: outlineStyle)
                glassLayer.fill(lensOuter, with: .color(stickerWhite))
                glassLayer.stroke(rightHand, with: .color(stickerWhite), style: outlineStyle)
                glassLayer.fill(rightHand, with: .color(stickerWhite))

                // Coral handle with inkBlue outline
                glassLayer.stroke(handlePath, with: .color(inkBlue), style: StrokeStyle(lineWidth: 7.4, lineCap: .round))
                glassLayer.stroke(handlePath, with: .color(coralDeck), style: StrokeStyle(lineWidth: 4.4, lineCap: .round))

                // Lens rim + translucent ice glass + crisp white glint
                glassLayer.fill(lensOuter, with: .color(sparkleIce.opacity(0.65)))
                let innerLens = Path(ellipseIn: CGRect(x: lensCenter.x - 10.2, y: lensCenter.y - 10.2, width: 20.4, height: 20.4))
                glassLayer.fill(innerLens, with: .color(.white.opacity(0.55)))

                var glint = Path()
                glint.move(to: CGPoint(x: lensCenter.x - 5.5, y: lensCenter.y - 4.5))
                glint.addLine(to: CGPoint(x: lensCenter.x - 1.0, y: lensCenter.y - 7.5))
                glint.move(to: CGPoint(x: lensCenter.x - 5.5, y: lensCenter.y + 0.5))
                glint.addLine(to: CGPoint(x: lensCenter.x + 2.5, y: lensCenter.y - 5.5))
                glassLayer.stroke(glint, with: .color(.white), style: StrokeStyle(lineWidth: 2.0, lineCap: .round))

                glassLayer.stroke(lensOuter, with: .color(inkBlue), lineWidth: 2.6)

                // Gripping hand
                glassLayer.fill(rightHand, with: .color(stickerWhite))
                glassLayer.stroke(rightHand, with: .color(inkBlue), lineWidth: 1.6)
            }

            // Search sparkle near top-right of lens
            drawRisingSparkle(in: &layer, origin: CGPoint(x: 109, y: 24), t: t, phaseOffset: 0.15, color: sparkleIce)
        }
    }

    // MARK: - Pose 6: Sleepy Nap

    private func drawSleepyNap(in ctx: inout GraphicsContext, size: CGSize, t: Double, mirrored: Bool) {
        let breathY = CGFloat(sin(t * 1.5)) * 1.5
        let headTilt = Angle.degrees(-7.0 + sin(t * 1.5) * 1.5)

        ctx.drawLayer { layer in
            if mirrored {
                layer.translateBy(x: size.width, y: 0)
                layer.scaleBy(x: -1, y: 1)
            }
            layer.translateBy(x: 4, y: 6)

            let outlineStyle = StrokeStyle(lineWidth: 6.0, lineCap: .round, lineJoin: .round)

            // Folded arms resting on bar edge
            let armsCushion = Path(roundedRect: CGRect(x: 22, y: 54, width: 64, height: 15), cornerRadius: 7.5)
            let leftFoldHand = Path(ellipseIn: CGRect(x: 34, y: 52.5, width: 12, height: 8.5))
            let rightFoldHand = Path(ellipseIn: CGRect(x: 61, y: 52.5, width: 12, height: 8.5))

            // White die-cut halo for arms
            for p in [armsCushion, leftFoldHand, rightFoldHand] {
                layer.stroke(p, with: .color(stickerWhite), style: outlineStyle)
                layer.fill(p, with: .color(stickerWhite))
            }

            // Head resting on folded arms (tilted & breathing)
            layer.drawLayer { headLayer in
                let headCenter = CGPoint(x: 52, y: 43 + breathY)
                headLayer.translateBy(x: headCenter.x, y: headCenter.y)
                headLayer.rotate(by: headTilt)
                headLayer.translateBy(x: -headCenter.x, y: -headCenter.y)

                let headPath = Path(ellipseIn: CGRect(x: headCenter.x - 16, y: headCenter.y - 13.5, width: 32, height: 27))
                let hairPath = curlyHairPath(centerX: headCenter.x, topY: headCenter.y - 21.5, scale: 1.0)
                for p in [headPath, hairPath] {
                    headLayer.stroke(p, with: .color(stickerWhite), style: outlineStyle)
                    headLayer.fill(p, with: .color(stickerWhite))
                }

                // Head details with sleeping eyes
                drawSleepingHead(in: &headLayer, center: headCenter, scale: 1.0)
            }

            // Folded sleeves & hands drawn cleanly along the bottom edge
            layer.fill(armsCushion, with: .color(teeDark))
            drawHalftoneDots(in: &layer, rect: CGRect(x: 25, y: 56.5, width: 58, height: 10), step: 3.8, color: .black.opacity(0.45), radius: 0.75)
            layer.stroke(armsCushion, with: .color(inkBlue), lineWidth: 1.5)

            for hand in [leftFoldHand, rightFoldHand] {
                layer.fill(hand, with: .color(stickerWhite))
                layer.stroke(hand, with: .color(inkBlue), lineWidth: 1.6)
            }
        }

        // Floating Zzz drawn outside the mirrored layer so the Z letters are always upright and readable
        ctx.drawLayer { zLayer in
            let driftDirection: CGFloat = mirrored ? -1.0 : 1.0
            let zOrigin = { (x: CGFloat, y: CGFloat) -> CGPoint in
                let rawX = x + 4
                let finalX = mirrored ? (size.width - rawX) : rawX
                return CGPoint(x: finalX, y: y + 6)
            }
            drawRisingZ(in: &zLayer, origin: zOrigin(82, 35), size: 7.5, t: t, phaseOffset: 0.0, driftDirection: driftDirection)
            drawRisingZ(in: &zLayer, origin: zOrigin(92, 26), size: 9.0, t: t, phaseOffset: 0.33, driftDirection: driftDirection)
            drawRisingZ(in: &zLayer, origin: zOrigin(103, 19), size: 10.5, t: t, phaseOffset: 0.66, driftDirection: driftDirection)
        }
    }

    // MARK: - Pose 7: Cool Shades

    private func drawCoolShades(in ctx: inout GraphicsContext, size: CGSize, t: Double) {
        let bobY = CGFloat(sin(t * 2.8)) * 1.6
        let nodDeg = sin(t * 1.4) * 3.0

        ctx.drawLayer { layer in
            layer.translateBy(x: 4, y: 6)

            let outlineStyle = StrokeStyle(lineWidth: 6.0, lineCap: .round, lineJoin: .round)

            // Torso + left resting hand + right hand raised to adjust shades
            let torsoPath = Path(roundedRect: CGRect(x: 37, y: 49, width: 34, height: 21), cornerRadius: 5)
            let leftHand = Path(ellipseIn: CGRect(x: 34, y: 63, width: 10.5, height: 7.4))
            var adjustArm = Path()
            adjustArm.move(to: CGPoint(x: 69, y: 56))
            adjustArm.addQuadCurve(to: CGPoint(x: 75, y: 37), control: CGPoint(x: 78, y: 50))
            let adjustHand = Path(ellipseIn: CGRect(x: 70.5, y: 32.5, width: 9.2, height: 7.2))
            let headCenter = CGPoint(x: 54, y: 34 + bobY)

            // White die-cut halo for torso & resting hand
            for p in [torsoPath, leftHand] {
                layer.stroke(p, with: .color(stickerWhite), style: outlineStyle)
                layer.fill(p, with: .color(stickerWhite))
            }

            // Head + sunglasses + adjusting hand with cool nod
            layer.drawLayer { headLayer in
                headLayer.translateBy(x: headCenter.x, y: headCenter.y + 12)
                headLayer.rotate(by: .degrees(nodDeg))
                headLayer.translateBy(x: -headCenter.x, y: -(headCenter.y + 12))

                let headPath = Path(ellipseIn: CGRect(x: headCenter.x - 16, y: headCenter.y - 13.5, width: 32, height: 27))
                let hairPath = curlyHairPath(centerX: headCenter.x, topY: headCenter.y - 21.5, scale: 1.0)
                let shadesOutline = Path(roundedRect: CGRect(x: headCenter.x - 16.5, y: headCenter.y - 5.2, width: 33, height: 10.5), cornerRadius: 3.5)

                headLayer.stroke(adjustArm, with: .color(stickerWhite), style: StrokeStyle(lineWidth: 10.5, lineCap: .round))
                for p in [headPath, hairPath, shadesOutline, adjustHand] {
                    headLayer.stroke(p, with: .color(stickerWhite), style: outlineStyle)
                    headLayer.fill(p, with: .color(stickerWhite))
                }
            }

            // Torso fill + halftone + drawstring
            layer.fill(torsoPath, with: .color(teeDark))
            drawHalftoneDots(in: &layer, rect: CGRect(x: 39, y: 51, width: 30, height: 17), step: 3.6, color: .black.opacity(0.45), radius: 0.8)
            layer.stroke(torsoPath, with: .color(inkBlue), lineWidth: 1.5)

            // Left resting hand
            layer.fill(leftHand, with: .color(stickerWhite))
            layer.stroke(leftHand, with: .color(inkBlue), lineWidth: 1.6)

            // Head + sunglasses + adjusting arm/hand details
            layer.drawLayer { headLayer in
                headLayer.translateBy(x: headCenter.x, y: headCenter.y + 12)
                headLayer.rotate(by: .degrees(nodDeg))
                headLayer.translateBy(x: -headCenter.x, y: -(headCenter.y + 12))

                // Raised sleeve arm reaching up to adjust the shades
                headLayer.stroke(adjustArm, with: .color(inkBlue), style: StrokeStyle(lineWidth: 7.0, lineCap: .round))
                headLayer.stroke(adjustArm, with: .color(teeDark), style: StrokeStyle(lineWidth: 4.4, lineCap: .round))

                drawShadesHead(in: &headLayer, center: headCenter, scale: 1.0)

                // Hand touching right temple of sunglasses
                headLayer.fill(adjustHand, with: .color(stickerWhite))
                headLayer.stroke(adjustHand, with: .color(inkBlue), lineWidth: 1.5)

                // Twinkling glint on the left sunglasses corner
                let pulse = 0.55 + 0.45 * sin(t * 4.2)
                drawStar(in: &headLayer, center: CGPoint(x: headCenter.x - 14.2, y: headCenter.y - 4.2), radius: CGFloat(4.5 * pulse), color: stickerWhite, stroke: inkBlue)
            }

            // Side sparkles
            drawRisingSparkle(in: &layer, origin: CGPoint(x: 22, y: 28), t: t, phaseOffset: 0.0, color: sparkleIce)
            drawRisingSparkle(in: &layer, origin: CGPoint(x: 94, y: 24), t: t, phaseOffset: 0.5, color: stickerWhite)
        }
    }

    // MARK: - Pose 8: Thumbs Up

    private func drawThumbsUp(in ctx: inout GraphicsContext, size: CGSize, t: Double) {
        let bobY = CGFloat(sin(t * 3.0)) * 1.6
        let thumbTilt = Angle.degrees(sin(t * 3.0) * 7.5)
        let blink = isBlinking(at: t)

        ctx.drawLayer { layer in
            layer.translateBy(x: 4, y: 6 + bobY)

            let outlineStyle = StrokeStyle(lineWidth: 6.0, lineCap: .round, lineJoin: .round)

            let torsoPath = Path(roundedRect: CGRect(x: 30, y: 49, width: 34, height: 21), cornerRadius: 5)
            let headCenter = CGPoint(x: 47, y: 34)
            let headPath = Path(ellipseIn: CGRect(x: headCenter.x - 16, y: headCenter.y - 13.5, width: 32, height: 27))
            let hairPath = curlyHairPath(centerX: headCenter.x, topY: headCenter.y - 21.5, scale: 1.0)
            let leftHand = Path(ellipseIn: CGRect(x: 27, y: 63, width: 10.5, height: 7.4))

            for p in [torsoPath, headPath, hairPath, leftHand] {
                layer.stroke(p, with: .color(stickerWhite), style: outlineStyle)
                layer.fill(p, with: .color(stickerWhite))
            }

            // Tee + halftone dots
            layer.fill(torsoPath, with: .color(teeDark))
            drawHalftoneDots(in: &layer, rect: CGRect(x: 32, y: 51, width: 30, height: 17), step: 3.6, color: .black.opacity(0.45), radius: 0.8)
            layer.stroke(torsoPath, with: .color(inkBlue), lineWidth: 1.5)

            // Left resting hand
            layer.fill(leftHand, with: .color(stickerWhite))
            layer.stroke(leftHand, with: .color(inkBlue), lineWidth: 1.6)

            // Happy smiling head
            drawHead(
                in: &layer,
                center: headCenter,
                scale: 1.0,
                pupilOffset: CGPoint(x: 0.6, y: 0.0),
                blink: blink,
                deadpan: false,
                smiling: true
            )

            // Raised right arm + thumbs-up hand
            layer.drawLayer { armLayer in
                armLayer.translateBy(x: 68, y: 57)
                armLayer.rotate(by: thumbTilt)
                armLayer.translateBy(x: -68, y: -57)

                var armStroke = Path()
                armStroke.move(to: CGPoint(x: 63, y: 58))
                armStroke.addLine(to: CGPoint(x: 78, y: 51))

                let fistPath = Path(roundedRect: CGRect(x: 77, y: 42, width: 14, height: 13.5), cornerRadius: 4.5)
                var thumbPath = Path()
                thumbPath.move(to: CGPoint(x: 79, y: 43.5))
                thumbPath.addCurve(
                    to: CGPoint(x: 82.5, y: 31),
                    control1: CGPoint(x: 77.5, y: 37),
                    control2: CGPoint(x: 79.5, y: 31)
                )
                thumbPath.addCurve(
                    to: CGPoint(x: 86, y: 43.5),
                    control1: CGPoint(x: 86, y: 31),
                    control2: CGPoint(x: 87, y: 38)
                )
                thumbPath.closeSubpath()

                // White die-cut halo
                armLayer.stroke(armStroke, with: .color(stickerWhite), style: StrokeStyle(lineWidth: 11.0, lineCap: .round))
                for p in [fistPath, thumbPath] {
                    armLayer.stroke(p, with: .color(stickerWhite), style: outlineStyle)
                    armLayer.fill(p, with: .color(stickerWhite))
                }

                // Arm sleeve
                armLayer.stroke(armStroke, with: .color(inkBlue), style: StrokeStyle(lineWidth: 7.4, lineCap: .round))
                armLayer.stroke(armStroke, with: .color(teeDark), style: StrokeStyle(lineWidth: 4.6, lineCap: .round))

                // Thumb + fist
                armLayer.fill(thumbPath, with: .color(stickerWhite))
                armLayer.stroke(thumbPath, with: .color(inkBlue), style: StrokeStyle(lineWidth: 1.6, lineJoin: .round))
                armLayer.fill(fistPath, with: .color(stickerWhite))
                armLayer.stroke(fistPath, with: .color(inkBlue), lineWidth: 1.6)

                // Curled finger crease lines
                var creases = Path()
                creases.move(to: CGPoint(x: 84.5, y: 46.2))
                creases.addLine(to: CGPoint(x: 90.2, y: 46.2))
                creases.move(to: CGPoint(x: 84.5, y: 50.2))
                creases.addLine(to: CGPoint(x: 90.2, y: 50.2))
                armLayer.stroke(creases, with: .color(inkBlue), style: StrokeStyle(lineWidth: 1.3, lineCap: .round))

                // Coral celebration rays around thumb
                var rays = Path()
                rays.move(to: CGPoint(x: 82, y: 24))
                rays.addLine(to: CGPoint(x: 82, y: 27.5))
                rays.move(to: CGPoint(x: 91, y: 27.5))
                rays.addLine(to: CGPoint(x: 94, y: 24.5))
                rays.move(to: CGPoint(x: 94.5, y: 36))
                rays.addLine(to: CGPoint(x: 98.5, y: 35))
                armLayer.stroke(rays, with: .color(stickerWhite), style: StrokeStyle(lineWidth: 4.2, lineCap: .round))
                armLayer.stroke(rays, with: .color(coralDeck), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
            }

            drawRisingSparkle(in: &layer, origin: CGPoint(x: 105, y: 28), t: t, phaseOffset: 0.2, color: sparkleIce)
        }
    }

    // MARK: - Pose 9: Iced Coffee

    private func drawIcedCoffee(in ctx: inout GraphicsContext, size: CGSize, t: Double) {
        let bobY = CGFloat(sin(t * 2.1)) * 1.4
        let sipDeg = -2.0 + sin(t * 2.1) * 4.0
        let blink = isBlinking(at: t)

        ctx.drawLayer { layer in
            layer.translateBy(x: 4, y: 6 + bobY)

            let outlineStyle = StrokeStyle(lineWidth: 6.0, lineCap: .round, lineJoin: .round)

            let torsoPath = Path(roundedRect: CGRect(x: 27, y: 49, width: 34, height: 21), cornerRadius: 5)
            let headCenter = CGPoint(x: 44, y: 34)
            let headPath = Path(ellipseIn: CGRect(x: headCenter.x - 16, y: headCenter.y - 13.5, width: 32, height: 27))
            let hairPath = curlyHairPath(centerX: headCenter.x, topY: headCenter.y - 21.5, scale: 1.0)
            let leftHand = Path(ellipseIn: CGRect(x: 24, y: 63, width: 10.5, height: 7.4))

            for p in [torsoPath, headPath, hairPath, leftHand] {
                layer.stroke(p, with: .color(stickerWhite), style: outlineStyle)
                layer.fill(p, with: .color(stickerWhite))
            }

            // Tee + halftone dots
            layer.fill(torsoPath, with: .color(teeDark))
            drawHalftoneDots(in: &layer, rect: CGRect(x: 29, y: 51, width: 30, height: 17), step: 3.6, color: .black.opacity(0.45), radius: 0.8)
            layer.stroke(torsoPath, with: .color(inkBlue), lineWidth: 1.5)

            // Left resting hand
            layer.fill(leftHand, with: .color(stickerWhite))
            layer.stroke(leftHand, with: .color(inkBlue), lineWidth: 1.6)

            // Relaxed happy head glancing toward the coffee
            drawHead(
                in: &layer,
                center: headCenter,
                scale: 1.0,
                pupilOffset: CGPoint(x: 1.4, y: 0.5),
                blink: blink,
                deadpan: false,
                smiling: true
            )

            // Iced coffee cup + coral straw + gripping hand
            layer.drawLayer { cupLayer in
                cupLayer.translateBy(x: 78, y: 58)
                cupLayer.rotate(by: .degrees(sipDeg))
                cupLayer.translateBy(x: -78, y: -58)

                var cupPath = Path()
                cupPath.move(to: CGPoint(x: 69, y: 40))
                cupPath.addLine(to: CGPoint(x: 91, y: 40))
                cupPath.addLine(to: CGPoint(x: 87.5, y: 67))
                cupPath.addLine(to: CGPoint(x: 72.5, y: 67))
                cupPath.closeSubpath()

                let lidPath = Path(roundedRect: CGRect(x: 67.5, y: 36.5, width: 25, height: 4.5), cornerRadius: 2.2)

                var strawPath = Path()
                strawPath.move(to: CGPoint(x: 80, y: 40))
                strawPath.addLine(to: CGPoint(x: 75, y: 24))
                strawPath.addLine(to: CGPoint(x: 68, y: 24))

                let rightHand = Path(ellipseIn: CGRect(x: 64, y: 51.5, width: 10.5, height: 7.8))

                // White die-cut halo
                cupLayer.stroke(strawPath, with: .color(stickerWhite), style: StrokeStyle(lineWidth: 7.5, lineCap: .round, lineJoin: .round))
                for p in [cupPath, lidPath, rightHand] {
                    cupLayer.stroke(p, with: .color(stickerWhite), style: outlineStyle)
                    cupLayer.fill(p, with: .color(stickerWhite))
                }

                // Coral straw
                cupLayer.stroke(strawPath, with: .color(inkBlue), style: StrokeStyle(lineWidth: 4.4, lineCap: .round, lineJoin: .round))
                cupLayer.stroke(strawPath, with: .color(coralDeck), style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))

                // Cup clear glass base
                cupLayer.fill(cupPath, with: .color(sparkleIce.opacity(0.45)))

                // Creamy milk layer (upper coffee)
                var creamPath = Path()
                creamPath.move(to: CGPoint(x: 70.2, y: 46))
                creamPath.addLine(to: CGPoint(x: 89.8, y: 46))
                creamPath.addLine(to: CGPoint(x: 88.8, y: 54))
                creamPath.addLine(to: CGPoint(x: 71.2, y: 54))
                creamPath.closeSubpath()
                cupLayer.fill(creamPath, with: .color(coffeeCream))

                // Rich iced coffee layer (lower)
                var coffeePath = Path()
                coffeePath.move(to: CGPoint(x: 71.2, y: 53.5))
                coffeePath.addLine(to: CGPoint(x: 88.8, y: 53.5))
                coffeePath.addLine(to: CGPoint(x: 87.5, y: 67))
                coffeePath.addLine(to: CGPoint(x: 72.5, y: 67))
                coffeePath.closeSubpath()
                cupLayer.fill(coffeePath, with: .color(coffeeDark))

                // Two floating ice cubes
                let ice1 = Path(roundedRect: CGRect(x: 73.5, y: 44.5, width: 5.2, height: 4.8), cornerRadius: 1.0)
                let ice2 = Path(roundedRect: CGRect(x: 80.8, y: 46.0, width: 5.0, height: 4.6), cornerRadius: 1.0)
                for ice in [ice1, ice2] {
                    cupLayer.fill(ice, with: .color(stickerWhite.opacity(0.88)))
                    cupLayer.stroke(ice, with: .color(inkBlue.opacity(0.65)), lineWidth: 0.9)
                }

                // Cup & lid outlines
                cupLayer.stroke(cupPath, with: .color(inkBlue), style: StrokeStyle(lineWidth: 1.6, lineJoin: .round))
                cupLayer.fill(lidPath, with: .color(sparkleIce))
                cupLayer.stroke(lidPath, with: .color(inkBlue), lineWidth: 1.5)

                // Right gripping hand
                cupLayer.fill(rightHand, with: .color(stickerWhite))
                cupLayer.stroke(rightHand, with: .color(inkBlue), lineWidth: 1.6)
            }

            drawRisingSparkle(in: &layer, origin: CGPoint(x: 105, y: 28), t: t, phaseOffset: 0.4, color: sparkleIce)
        }
    }

    // MARK: - Shared Character Drawing Helpers

    private func curlyHairPath(centerX: CGFloat, topY: CGFloat, scale: CGFloat) -> Path {
        var p = Path()
        let x = { (dx: CGFloat) in centerX + dx * scale }
        let y = { (dy: CGFloat) in topY + dy * scale }

        p.move(to: CGPoint(x: x(-17), y: y(18)))
        p.addCurve(to: CGPoint(x: x(-9), y: y(2)), control1: CGPoint(x: x(-21), y: y(9)), control2: CGPoint(x: x(-16), y: y(1)))
        p.addCurve(to: CGPoint(x: x(8), y: y(2)), control1: CGPoint(x: x(-6), y: y(-4)), control2: CGPoint(x: x(5), y: y(-4)))
        p.addCurve(to: CGPoint(x: x(17), y: y(17)), control1: CGPoint(x: x(16), y: y(1)), control2: CGPoint(x: x(21), y: y(9)))
        p.addCurve(to: CGPoint(x: x(7), y: y(15)), control1: CGPoint(x: x(14), y: y(13)), control2: CGPoint(x: x(10), y: y(13)))
        p.addCurve(to: CGPoint(x: x(-7), y: y(15)), control1: CGPoint(x: x(3), y: y(10)), control2: CGPoint(x: x(-3), y: y(10)))
        p.addCurve(to: CGPoint(x: x(-17), y: y(18)), control1: CGPoint(x: x(-11), y: y(13)), control2: CGPoint(x: x(-14), y: y(14)))
        p.closeSubpath()
        return p
    }

    private func drawHead(
        in ctx: inout GraphicsContext,
        center: CGPoint,
        scale: CGFloat,
        pupilOffset: CGPoint,
        blink: Bool,
        deadpan: Bool,
        smiling: Bool
    ) {
        let rx = 16.0 * scale
        let ry = 13.5 * scale

        // Ears
        let earR = 3.5 * scale
        let leftEar = Path(ellipseIn: CGRect(x: center.x - rx - earR * 0.6, y: center.y - earR * 0.8, width: earR * 2, height: earR * 2))
        let rightEar = Path(ellipseIn: CGRect(x: center.x + rx - earR * 1.4, y: center.y - earR * 0.8, width: earR * 2, height: earR * 2))
        for ear in [leftEar, rightEar] {
            ctx.fill(ear, with: .color(faceFill))
            ctx.stroke(ear, with: .color(inkBlue), lineWidth: 1.4)
        }

        // Face
        let face = Path(ellipseIn: CGRect(x: center.x - rx, y: center.y - ry, width: rx * 2, height: ry * 2))
        ctx.fill(face, with: .color(faceFill))
        ctx.stroke(face, with: .color(inkBlue), lineWidth: 1.6)

        // Curly dark hair
        let hair = curlyHairPath(centerX: center.x, topY: center.y - 21.0 * scale, scale: scale)
        ctx.fill(hair, with: .color(hairDark))

        // Cobalt-rimmed glasses
        let lensW = 11.4 * scale
        let lensH = 9.0 * scale
        let lensY = center.y - 4.4 * scale
        let leftLens = Path(roundedRect: CGRect(x: center.x - 13.4 * scale, y: lensY, width: lensW, height: lensH), cornerRadius: 4.0 * scale)
        let rightLens = Path(roundedRect: CGRect(x: center.x + 2.0 * scale, y: lensY, width: lensW, height: lensH), cornerRadius: 4.0 * scale)

        for lens in [leftLens, rightLens] {
            ctx.fill(lens, with: .color(.white))
            ctx.stroke(lens, with: .color(inkBlue), lineWidth: 2.0 * scale)
        }

        var bridge = Path()
        bridge.move(to: CGPoint(x: center.x - 2.0 * scale, y: lensY + lensH * 0.45))
        bridge.addLine(to: CGPoint(x: center.x + 2.0 * scale, y: lensY + lensH * 0.45))
        ctx.stroke(bridge, with: .color(inkBlue), lineWidth: 1.9 * scale)

        // Eyes / Blink
        let leftEyeX = center.x - 7.7 * scale + pupilOffset.x * scale
        let rightEyeX = center.x + 7.7 * scale + pupilOffset.x * scale
        let eyeY = lensY + lensH * 0.56 + pupilOffset.y * scale

        if blink {
            var bPath = Path()
            bPath.move(to: CGPoint(x: center.x - 11.5 * scale, y: eyeY))
            bPath.addLine(to: CGPoint(x: center.x - 4.0 * scale, y: eyeY))
            bPath.move(to: CGPoint(x: center.x + 4.0 * scale, y: eyeY))
            bPath.addLine(to: CGPoint(x: center.x + 11.5 * scale, y: eyeY))
            ctx.stroke(bPath, with: .color(inkBlue), style: StrokeStyle(lineWidth: 1.7 * scale, lineCap: .round))
        } else {
            let pr = 2.1 * scale
            ctx.fill(Path(ellipseIn: CGRect(x: leftEyeX - pr, y: eyeY - pr, width: pr * 2, height: pr * 2)), with: .color(hairDark))
            ctx.fill(Path(ellipseIn: CGRect(x: rightEyeX - pr, y: eyeY - pr, width: pr * 2, height: pr * 2)), with: .color(hairDark))

            if deadpan {
                var lids = Path()
                let lidY = lensY + 2.5 * scale
                lids.move(to: CGPoint(x: center.x - 12.6 * scale, y: lidY))
                lids.addLine(to: CGPoint(x: center.x - 2.8 * scale, y: lidY))
                lids.move(to: CGPoint(x: center.x + 2.8 * scale, y: lidY))
                lids.addLine(to: CGPoint(x: center.x + 12.6 * scale, y: lidY))
                ctx.stroke(lids, with: .color(inkBlue), style: StrokeStyle(lineWidth: 1.7 * scale, lineCap: .round))
            }
        }

        // Mouth
        var mouth = Path()
        let my = center.y + 8.6 * scale
        mouth.move(to: CGPoint(x: center.x - 3.0 * scale, y: my))
        if smiling {
            mouth.addQuadCurve(to: CGPoint(x: center.x + 3.0 * scale, y: my), control: CGPoint(x: center.x, y: my + 2.5 * scale))
        } else {
            mouth.addQuadCurve(to: CGPoint(x: center.x + 3.0 * scale, y: my), control: CGPoint(x: center.x, y: my - 1.9 * scale))
        }
        ctx.stroke(mouth, with: .color(inkBlue), style: StrokeStyle(lineWidth: 1.6 * scale, lineCap: .round))
    }

    private func drawHalftoneDots(
        in ctx: inout GraphicsContext,
        rect: CGRect,
        step: CGFloat,
        color: Color,
        radius: CGFloat
    ) {
        var y = rect.minY
        while y <= rect.maxY {
            var x = rect.minX
            while x <= rect.maxX {
                ctx.fill(Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)), with: .color(color))
                x += step
            }
            y += step
        }
    }

    private func drawRisingSparkle(
        in ctx: inout GraphicsContext,
        origin: CGPoint,
        t: Double,
        phaseOffset: Double,
        color: Color
    ) {
        let p = (t * 1.1 + phaseOffset).truncatingRemainder(dividingBy: 1.0)
        let alpha = p < 0.35 ? (p / 0.35) : (1.0 - (p - 0.35) / 0.65)
        let y = origin.y - CGFloat(p) * 14.0
        let r = CGFloat(3.4 * (0.65 + 0.35 * sin(p * .pi)))

        var star = Path()
        star.move(to: CGPoint(x: origin.x, y: y - r))
        star.addLine(to: CGPoint(x: origin.x + r * 0.32, y: y - r * 0.32))
        star.addLine(to: CGPoint(x: origin.x + r, y: y))
        star.addLine(to: CGPoint(x: origin.x + r * 0.32, y: y + r * 0.32))
        star.addLine(to: CGPoint(x: origin.x, y: y + r))
        star.addLine(to: CGPoint(x: origin.x - r * 0.32, y: y + r * 0.32))
        star.addLine(to: CGPoint(x: origin.x - r, y: y))
        star.addLine(to: CGPoint(x: origin.x - r * 0.32, y: y - r * 0.32))
        star.closeSubpath()

        ctx.fill(star, with: .color(color.opacity(max(0, alpha))))
    }

    private func drawSleepingHead(in ctx: inout GraphicsContext, center: CGPoint, scale: CGFloat) {
        let rx = 16.0 * scale
        let ry = 13.5 * scale

        let earR = 3.5 * scale
        let leftEar = Path(ellipseIn: CGRect(x: center.x - rx - earR * 0.6, y: center.y - earR * 0.8, width: earR * 2, height: earR * 2))
        let rightEar = Path(ellipseIn: CGRect(x: center.x + rx - earR * 1.4, y: center.y - earR * 0.8, width: earR * 2, height: earR * 2))
        for ear in [leftEar, rightEar] {
            ctx.fill(ear, with: .color(faceFill))
            ctx.stroke(ear, with: .color(inkBlue), lineWidth: 1.4)
        }

        let face = Path(ellipseIn: CGRect(x: center.x - rx, y: center.y - ry, width: rx * 2, height: ry * 2))
        ctx.fill(face, with: .color(faceFill))
        ctx.stroke(face, with: .color(inkBlue), lineWidth: 1.6)

        let hair = curlyHairPath(centerX: center.x, topY: center.y - 21.0 * scale, scale: scale)
        ctx.fill(hair, with: .color(hairDark))

        // Cobalt-rimmed glasses
        let lensW = 11.4 * scale
        let lensH = 9.0 * scale
        let lensY = center.y - 4.4 * scale
        let leftLens = Path(roundedRect: CGRect(x: center.x - 13.4 * scale, y: lensY, width: lensW, height: lensH), cornerRadius: 4.0 * scale)
        let rightLens = Path(roundedRect: CGRect(x: center.x + 2.0 * scale, y: lensY, width: lensW, height: lensH), cornerRadius: 4.0 * scale)
        for lens in [leftLens, rightLens] {
            ctx.fill(lens, with: .color(.white))
            ctx.stroke(lens, with: .color(inkBlue), lineWidth: 2.0 * scale)
        }
        var bridge = Path()
        bridge.move(to: CGPoint(x: center.x - 2.0 * scale, y: lensY + lensH * 0.45))
        bridge.addLine(to: CGPoint(x: center.x + 2.0 * scale, y: lensY + lensH * 0.45))
        ctx.stroke(bridge, with: .color(inkBlue), lineWidth: 1.9 * scale)

        // Peaceful closed sleeping eye curves
        let eyeY = lensY + lensH * 0.56
        var sleepEyes = Path()
        sleepEyes.move(to: CGPoint(x: center.x - 11.2 * scale, y: eyeY - 0.6 * scale))
        sleepEyes.addQuadCurve(to: CGPoint(x: center.x - 4.2 * scale, y: eyeY - 0.6 * scale), control: CGPoint(x: center.x - 7.7 * scale, y: eyeY + 2.8 * scale))
        sleepEyes.move(to: CGPoint(x: center.x + 4.2 * scale, y: eyeY - 0.6 * scale))
        sleepEyes.addQuadCurve(to: CGPoint(x: center.x + 11.2 * scale, y: eyeY - 0.6 * scale), control: CGPoint(x: center.x + 7.7 * scale, y: eyeY + 2.8 * scale))
        ctx.stroke(sleepEyes, with: .color(inkBlue), style: StrokeStyle(lineWidth: 1.7 * scale, lineCap: .round))

        // Small relaxed snooze mouth ("o")
        let mouthRect = CGRect(x: center.x - 1.8 * scale, y: center.y + 6.9 * scale, width: 3.6 * scale, height: 3.0 * scale)
        ctx.stroke(Path(ellipseIn: mouthRect), with: .color(inkBlue), lineWidth: 1.4 * scale)
    }

    private func drawShadesHead(in ctx: inout GraphicsContext, center: CGPoint, scale: CGFloat) {
        let rx = 16.0 * scale
        let ry = 13.5 * scale

        let earR = 3.5 * scale
        let leftEar = Path(ellipseIn: CGRect(x: center.x - rx - earR * 0.6, y: center.y - earR * 0.8, width: earR * 2, height: earR * 2))
        let rightEar = Path(ellipseIn: CGRect(x: center.x + rx - earR * 1.4, y: center.y - earR * 0.8, width: earR * 2, height: earR * 2))
        for ear in [leftEar, rightEar] {
            ctx.fill(ear, with: .color(faceFill))
            ctx.stroke(ear, with: .color(inkBlue), lineWidth: 1.4)
        }

        let face = Path(ellipseIn: CGRect(x: center.x - rx, y: center.y - ry, width: rx * 2, height: ry * 2))
        ctx.fill(face, with: .color(faceFill))
        ctx.stroke(face, with: .color(inkBlue), lineWidth: 1.6)

        let hair = curlyHairPath(centerX: center.x, topY: center.y - 21.0 * scale, scale: scale)
        ctx.fill(hair, with: .color(hairDark))

        // Chunky cool dark sunglasses
        let lensW = 13.0 * scale
        let lensH = 9.4 * scale
        let lensY = center.y - 4.8 * scale
        let leftLens = Path(roundedRect: CGRect(x: center.x - 14.8 * scale, y: lensY, width: lensW, height: lensH), cornerRadius: 2.8 * scale)
        let rightLens = Path(roundedRect: CGRect(x: center.x + 1.8 * scale, y: lensY, width: lensW, height: lensH), cornerRadius: 2.8 * scale)

        for lens in [leftLens, rightLens] {
            ctx.fill(lens, with: .color(hairDark))
            ctx.stroke(lens, with: .color(inkBlue), lineWidth: 1.9 * scale)
        }

        var bridge = Path()
        bridge.move(to: CGPoint(x: center.x - 2.0 * scale, y: lensY + 2.4 * scale))
        bridge.addLine(to: CGPoint(x: center.x + 2.0 * scale, y: lensY + 2.4 * scale))
        ctx.stroke(bridge, with: .color(inkBlue), style: StrokeStyle(lineWidth: 2.4 * scale, lineCap: .round))

        // Crisp white diagonal shine streaks on both lenses
        var shine = Path()
        shine.move(to: CGPoint(x: center.x - 11.4 * scale, y: lensY + 7.0 * scale))
        shine.addLine(to: CGPoint(x: center.x - 7.6 * scale, y: lensY + 2.2 * scale))
        shine.move(to: CGPoint(x: center.x - 7.8 * scale, y: lensY + 7.2 * scale))
        shine.addLine(to: CGPoint(x: center.x - 5.4 * scale, y: lensY + 4.2 * scale))
        shine.move(to: CGPoint(x: center.x + 5.2 * scale, y: lensY + 7.0 * scale))
        shine.addLine(to: CGPoint(x: center.x + 9.0 * scale, y: lensY + 2.2 * scale))
        shine.move(to: CGPoint(x: center.x + 8.8 * scale, y: lensY + 7.2 * scale))
        shine.addLine(to: CGPoint(x: center.x + 11.2 * scale, y: lensY + 4.2 * scale))
        ctx.stroke(shine, with: .color(stickerWhite.opacity(0.9)), style: StrokeStyle(lineWidth: 1.5 * scale, lineCap: .round))

        // Confident smirk
        var smirk = Path()
        let my = center.y + 8.4 * scale
        smirk.move(to: CGPoint(x: center.x - 2.4 * scale, y: my + 0.4 * scale))
        smirk.addQuadCurve(to: CGPoint(x: center.x + 4.0 * scale, y: my - 0.8 * scale), control: CGPoint(x: center.x + 1.2 * scale, y: my + 1.8 * scale))
        ctx.stroke(smirk, with: .color(inkBlue), style: StrokeStyle(lineWidth: 1.6 * scale, lineCap: .round))
    }

    private func drawRisingZ(
        in ctx: inout GraphicsContext,
        origin: CGPoint,
        size: CGFloat,
        t: Double,
        phaseOffset: Double,
        driftDirection: CGFloat = 1.0
    ) {
        let p = (t * 0.45 + phaseOffset).truncatingRemainder(dividingBy: 1.0)
        let alpha = t == 0.0 ? 0.85 : (p < 0.25 ? (p / 0.25) : (1.0 - (p - 0.25) / 0.75))
        let dx = t == 0.0 ? 0.0 : CGFloat(p) * 5.0 * driftDirection
        let dy = t == 0.0 ? 0.0 : -CGFloat(p) * 11.0
        let x = origin.x + dx
        let y = origin.y + dy
        let half = size * 0.42

        var zPath = Path()
        zPath.move(to: CGPoint(x: x - half, y: y - half))
        zPath.addLine(to: CGPoint(x: x + half, y: y - half))
        zPath.addLine(to: CGPoint(x: x - half, y: y + half))
        zPath.addLine(to: CGPoint(x: x + half, y: y + half))

        let clamped = max(0, alpha)
        ctx.stroke(zPath, with: .color(stickerWhite.opacity(clamped)), style: StrokeStyle(lineWidth: 4.2, lineCap: .round, lineJoin: .round))
        ctx.stroke(zPath, with: .color(inkBlue.opacity(clamped)), style: StrokeStyle(lineWidth: 1.7, lineCap: .round, lineJoin: .round))
    }

    private func drawStar(
        in ctx: inout GraphicsContext,
        center: CGPoint,
        radius r: CGFloat,
        color: Color,
        stroke: Color
    ) {
        var star = Path()
        star.move(to: CGPoint(x: center.x, y: center.y - r))
        star.addLine(to: CGPoint(x: center.x + r * 0.3, y: center.y - r * 0.3))
        star.addLine(to: CGPoint(x: center.x + r, y: center.y))
        star.addLine(to: CGPoint(x: center.x + r * 0.3, y: center.y + r * 0.3))
        star.addLine(to: CGPoint(x: center.x, y: center.y + r))
        star.addLine(to: CGPoint(x: center.x - r * 0.3, y: center.y + r * 0.3))
        star.addLine(to: CGPoint(x: center.x - r, y: center.y))
        star.addLine(to: CGPoint(x: center.x - r * 0.3, y: center.y - r * 0.3))
        star.closeSubpath()
        ctx.stroke(star, with: .color(stroke), style: StrokeStyle(lineWidth: 1.2, lineJoin: .round))
        ctx.fill(star, with: .color(color))
    }
}
