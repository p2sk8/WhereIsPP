import AppKit

@MainActor
final class LauncherPanel: NSPanel {
    static let panelWidth: CGFloat = 640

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
        hasShadow = true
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
        let topY = visible.maxY - (visible.height * 0.20)
        let y = max(visible.minY + 24, topY - height)

        setFrame(NSRect(x: x.rounded(), y: y.rounded(), width: Self.panelWidth, height: height.rounded()), display: true)
    }

    func updateHeightAnchoredTop(_ targetHeight: CGFloat) {
        let clamped = max(60, min(targetHeight, 520)).rounded()
        guard abs(frame.height - clamped) > 0.5 else { return }

        let topY = frame.maxY
        let newY = topY - clamped
        let newFrame = NSRect(x: frame.origin.x, y: newY, width: Self.panelWidth, height: clamped)
        setFrame(newFrame, display: true, animate: false)
    }
}
