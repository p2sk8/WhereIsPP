import AppKit

@MainActor
final class LauncherPanel: NSPanel {
    static let cardWidth: CGFloat = 640
    static let sideInset: CGFloat = 56
    static let topMascotInset: CGFloat = 76
    static let bottomShadowInset: CGFloat = 24
    static let panelWidth: CGFloat = cardWidth + sideInset * 2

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

    func positionOnActiveScreen(height: CGFloat) {
        let mouseLocation = NSEvent.mouseLocation
        let activeScreen = NSScreen.screens.first(where: { NSMouseInRect(mouseLocation, $0.frame, false) })
            ?? NSScreen.main
            ?? NSScreen.screens.first

        guard let screen = activeScreen else { return }

        let visible = screen.visibleFrame
        let x = visible.midX - (Self.panelWidth / 2.0)
        // Anchor the search card ~20% down from top, leaving transparent top headroom for the mascot
        let cardTopY = visible.maxY - (visible.height * 0.20)
        let panelTopY = min(visible.maxY - 6, cardTopY + Self.topMascotInset)
        let y = max(visible.minY + 12, panelTopY - height)

        setFrame(NSRect(x: x.rounded(), y: y.rounded(), width: Self.panelWidth, height: height.rounded()), display: true)
    }

    func updateHeightAnchoredTop(_ targetHeight: CGFloat) {
        let clamped = max(140, min(targetHeight, 620)).rounded()
        guard abs(frame.height - clamped) > 0.5 else { return }

        let topY = frame.maxY
        let newY = topY - clamped
        let newFrame = NSRect(x: frame.origin.x, y: newY, width: Self.panelWidth, height: clamped)
        setFrame(newFrame, display: true, animate: false)
    }
}
