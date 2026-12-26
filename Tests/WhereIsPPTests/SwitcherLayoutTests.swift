import CoreGraphics
import Testing
@testable import WhereIsPPCore

@Suite("SwitcherLayout")
struct SwitcherLayoutTests {
    private let laptop = CGSize(width: 1440, height: 875)

    @Test("Large is the default, and each size is bigger than the one before")
    func sizes() {
        #expect(SwitcherIconSize.standard == .large)
        #expect(SwitcherIconSize.allCases.map(\.points) == [44, 56, 72, 96])
        #expect(SwitcherIconSize(rawValue: "extraLarge") == .extraLarge)
    }

    @Test("Small with a few apps is the size from before the choice existed")
    func smallIsUnchanged() {
        let layout = SwitcherLayout(appCount: 5, size: .small, available: laptop)
        #expect(layout.cellSize == 56)
        #expect(layout.appStripHeight == 78)
        #expect(layout.cardSize == CGSize(width: 600, height: 300))
        #expect(layout.panelSize == CGSize(width: 660, height: 410))
    }

    @Test("The panel gets wider first, then uses more even rows, and keeps the icon size")
    func widensThenWraps() {
        let few = SwitcherLayout(appCount: 8, size: .large, available: laptop)
        #expect(few.rows == 1 && few.cardSize.width > 600)
        let many = SwitcherLayout(appCount: 16, size: .large, available: laptop)
        #expect(many.rows == 2 && many.columns == 8)
        #expect(many.iconSize == 72)
    }

    @Test("Icons get smaller when the rows are too tall for the screen")
    func shrinksOnSmallScreens() {
        let layout = SwitcherLayout(appCount: 30, size: .extraLarge, available: CGSize(width: 1024, height: 640))
        #expect(layout.iconSize < 96)
        #expect(layout.iconSize >= 44)
    }

    @Test("Never goes past the screen edge, and every app has a place", arguments: SwitcherIconSize.allCases)
    func alwaysFits(size: SwitcherIconSize) {
        let screens = [
            CGRect(x: 0, y: 0, width: 1024, height: 640), CGRect(x: 0, y: 0, width: 1280, height: 720),
            CGRect(x: 0, y: 0, width: 1440, height: 900), CGRect(x: -1080, y: 300, width: 1080, height: 1920),
            CGRect(x: 1440, y: -200, width: 2560, height: 1440)
        ]
        for screen in screens {
            // A menu bar on top and a tall Dock below
            let visible = CGRect(x: screen.minX, y: screen.minY + 90, width: screen.width, height: screen.height - 125)
            for count in 1...80 {
                let layout = SwitcherLayout(appCount: count, size: size, available: visible.size)
                let icons = CGFloat(layout.columns) * (layout.cellSize + SwitcherLayout.spacing) - SwitcherLayout.spacing
                #expect(visible.contains(layout.frame(screen: screen, visible: visible)), "\(count) apps on \(screen.size)")
                #expect(icons + SwitcherLayout.sidePadding * 2 <= layout.cardSize.width)
                #expect(layout.columns * layout.rows >= count)
                #expect(layout.iconSize <= size.points)
            }
        }
    }
}
