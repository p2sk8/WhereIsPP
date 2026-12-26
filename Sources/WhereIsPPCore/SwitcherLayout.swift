import CoreGraphics

public enum SwitcherIconSize: String, CaseIterable, Identifiable, Sendable {
    case small, medium, large, extraLarge

    public static let standard = SwitcherIconSize.large

    public var id: String { rawValue }

    /// The width and height of an app icon.
    public var points: CGFloat {
        switch self {
        case .small: return 44
        case .medium: return 56
        case .large: return 72
        case .extraLarge: return 96
        }
    }

    public var title: String {
        switch self {
        case .small: return "Small"
        case .medium: return "Medium"
        case .large: return "Large"
        case .extraLarge: return "Extra Large"
        }
    }
}

/// Sizes of the switcher panel. The panel first gets wider, then uses more rows, and only makes the
/// icons smaller when the rows would not fit on the screen.
public struct SwitcherLayout: Equatable, Sendable {
    public static let spacing: CGFloat = 4
    public static let sidePadding: CGFloat = 14
    public static let windowStripHeight: CGFloat = 146
    public static let nameHeight: CGFloat = 40
    /// Room around the card for the mascot and the shadow.
    public static let topInset: CGFloat = 76
    public static let sideInset: CGFloat = 30
    public static let bottomInset: CGFloat = 34

    static let minCardWidth: CGFloat = 600
    static let maxCardWidth: CGFloat = 1100
    static let stripPadding: CGFloat = 11
    /// Name row, window tiles, footer and two lines.
    static let heightBelowApps: CGFloat = 222
    static let smallestIcon: CGFloat = 16

    public let iconSize: CGFloat
    public let columns: Int
    public let rows: Int
    public let cardSize: CGSize

    /// An icon with the space for its highlight.
    public var cellSize: CGFloat { Self.cellSize(iconSize) }
    public var appStripHeight: CGFloat { Self.stripHeight(rows: rows, cell: cellSize) }

    public var panelSize: CGSize {
        CGSize(width: cardSize.width + Self.sideInset * 2, height: cardSize.height + Self.topInset + Self.bottomInset)
    }

    /// `available` is the part of the screen without the menu bar and the Dock.
    public init(appCount: Int, size: SwitcherIconSize, available: CGSize) {
        let count = max(1, appCount)
        let widest = min(Self.maxCardWidth, available.width - Self.sideInset * 2)
        let tallest = available.height - Self.topInset - Self.bottomInset - Self.heightBelowApps

        var icon = size.points
        var rows = Self.rows(count, icon: icon, width: widest)
        while icon > Self.smallestIcon, Self.stripHeight(rows: rows, cell: Self.cellSize(icon)) > tallest {
            icon -= 2
            rows = Self.rows(count, icon: icon, width: widest)
        }

        iconSize = icon
        self.rows = rows
        // Even rows look better than one full row and a single icon below it
        columns = (count + rows - 1) / rows
        let cell = Self.cellSize(icon)
        let needed = CGFloat(columns) * (cell + Self.spacing) - Self.spacing + Self.sidePadding * 2
        cardSize = CGSize(
            width: min(widest, max(Self.minCardWidth, needed)).rounded(.down),
            height: Self.stripHeight(rows: rows, cell: cell) + Self.heightBelowApps
        )
    }

    /// In the middle of the screen, and always inside the part without the menu bar and the Dock.
    public func frame(screen: CGRect, visible: CGRect) -> CGRect {
        let size = panelSize
        func place(_ middle: CGFloat, _ length: CGFloat, _ low: CGFloat, _ high: CGFloat) -> CGFloat {
            max(low, min((middle - length / 2).rounded(), high - length))
        }
        return CGRect(
            origin: CGPoint(
                x: place(screen.midX, size.width, visible.minX, visible.maxX),
                y: place(screen.midY, size.height, visible.minY, visible.maxY)
            ),
            size: size
        )
    }

    private static func cellSize(_ icon: CGFloat) -> CGFloat {
        icon + max(12, (icon / 4).rounded())
    }

    private static func stripHeight(rows: Int, cell: CGFloat) -> CGFloat {
        CGFloat(rows) * (cell + spacing) - spacing + stripPadding * 2
    }

    private static func rows(_ count: Int, icon: CGFloat, width: CGFloat) -> Int {
        let perRow = max(1, Int((width - sidePadding * 2 + spacing) / (cellSize(icon) + spacing)))
        return (count + perRow - 1) / perRow
    }
}
