import AppKit
import SwiftUI
import WhereIsPPCore

/// Never takes the keyboard: the keys come from `SwitcherEventTap`, and the front app stays in front.
@MainActor
final class SwitcherPanel: NSPanel {
    init(switcher: AppSwitcher) {
        super.init(
            contentRect: NSRect(origin: .zero, size: switcher.layout.panelSize),
            styleMask: [.nonactivatingPanel, .borderless],
            backing: .buffered,
            defer: false
        )
        level = .popUpMenu
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        animationBehavior = .none
        isReleasedWhenClosed = false
        contentView = FirstClickHostingView(rootView: SwitcherView(switcher: switcher))
        // Draw once now, so the first real use is not slower than the others
        layoutIfNeeded()
        displayIfNeeded()
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// The panel is never the key window, so the first click must count.
private final class FirstClickHostingView: NSHostingView<SwitcherView> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
