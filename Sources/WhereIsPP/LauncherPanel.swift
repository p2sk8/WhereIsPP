import AppKit
import WhereIsPPCore

@MainActor
final class LauncherPanel: NSPanel {
    static let cardWidth: CGFloat = 640
    static let sideInset: CGFloat = 86
    static let topMascotInset: CGFloat = 80
    static let bottomShadowInset: CGFloat = 24
    static let bottomMascotInset: CGFloat = 82
    static let panelWidth: CGFloat = cardWidth + sideInset * 2
    static let maxPanelHeight: CGFloat = 700

    init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect,
            styleMask: [.nonactivatingPanel, .borderless, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )

        isFloatingPanel = true
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        isOpaque = false
        backgroundColor = .clear
        // SwiftUI renders the drop shadow on the card & mascot so 30fps animations never jitter
        hasShadow = false
        isMovableByWindowBackground = false
        hidesOnDeactivate = false
        animationBehavior = .utilityWindow
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    private func activeScreen() -> NSScreen? {
        let mouseLocation = NSEvent.mouseLocation
        return NSScreen.screens.first(where: { NSMouseInRect(mouseLocation, $0.frame, false) })
            ?? NSScreen.main
            ?? NSScreen.screens.first
    }

    /// Computes how much room exists on the active screen around the launcher card for placing a sticker.
    func availableMascotSpace(cardHeight: CGFloat) -> MascotSpace {
        guard let screen = activeScreen() else { return .standard }
        let visible = screen.visibleFrame
        let cardTopY = visible.maxY - (visible.height * 0.20)
        let topRoom = max(0, (visible.maxY - 6) - cardTopY)
        let cardBottomY = cardTopY - cardHeight
        let bottomRoom = max(0, cardBottomY - (visible.minY + 12))
        let sideRoom = max(0, (visible.width - Self.cardWidth) / 2.0)
        return MascotSpace(
            top: Double(topRoom),
            bottom: Double(bottomRoom),
            left: Double(sideRoom),
            right: Double(sideRoom),
            cardWidth: Double(Self.cardWidth),
            cardHeight: Double(cardHeight)
        )
    }

    func positionOnActiveScreen(height: CGFloat) {
        guard let screen = activeScreen() else { return }

        let visible = screen.visibleFrame
        let x = visible.midX - (Self.panelWidth / 2.0)
        // Anchor the search card ~20% down from top, leaving transparent top headroom for the mascot
        let cardTopY = visible.maxY - (visible.height * 0.20)
        let panelTopY = min(visible.maxY - 6, cardTopY + Self.topMascotInset)
        let y = max(visible.minY + 12, panelTopY - height)

        setFrame(NSRect(x: x.rounded(), y: y.rounded(), width: Self.panelWidth, height: height.rounded()), display: true)
    }

    func updateHeightAnchoredTop(_ targetHeight: CGFloat) {
        let clamped = max(140, min(targetHeight, Self.maxPanelHeight)).rounded()
        guard abs(frame.height - clamped) > 0.5 else { return }

        let topY = frame.maxY
        let newY = topY - clamped
        let newFrame = NSRect(x: frame.origin.x, y: newY, width: Self.panelWidth, height: clamped)
        setFrame(newFrame, display: true, animate: false)
    }
}
