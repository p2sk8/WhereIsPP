import SwiftUI
import WhereIsPPCore

struct MascotView: View {
    let pose: MascotPose
    let isStreamingAI: Bool
    let isVisible: Bool

    private var activePose: MascotPose {
        isStreamingAI ? .keyboardGremlin : pose
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !isVisible)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            Canvas { context, size in
                switch activePose {
                case .skateboardCruiser:
                    drawSkateboardCruiser(in: &context, size: size, t: t)
                case .keyboardGremlin:
                    drawKeyboardGremlin(in: &context, size: size, t: t, fast: isStreamingAI)
                case .sideClinger:
                    drawSideClinger(in: &context, size: size, t: t)
                case .peekingEdge:
                    drawPeekingEdge(in: &context, size: size, t: t)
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
}
