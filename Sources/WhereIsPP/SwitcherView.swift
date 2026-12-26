import AppKit
import SwiftUI
import WhereIsPPCore

/// Icons in a row, with the windows of the picked app below.
struct SwitcherView: View {
    static let cardSize = CGSize(width: 600, height: 300)
    static let topInset: CGFloat = 76
    static let sideInset: CGFloat = 30
    static var panelSize: CGSize {
        CGSize(width: cardSize.width + sideInset * 2, height: cardSize.height + topInset + 34)
    }

    let switcher: AppSwitcher

    private var palette: ThemePalette { switcher.themeStore.palette }

    var body: some View {
        ZStack(alignment: .top) {
            card
                .padding(.top, Self.topInset)
                .padding(.horizontal, Self.sideInset)
            if switcher.themeStore.showMascot {
                MascotView(pose: .keyboardGremlin, isStreamingAI: false, isVisible: switcher.isPanelVisible)
                    .frame(width: 132, height: 80)
                    .frame(maxWidth: .infinity, alignment: .topTrailing)
                    .padding(.top, 6)
                    .padding(.trailing, Self.sideInset + 14)
            }
        }
        .frame(width: Self.panelSize.width, height: Self.panelSize.height, alignment: .top)
        .preferredColorScheme(palette.colorScheme)
    }

    private var card: some View {
        VStack(spacing: 0) {
            if let session = switcher.session {
                appStrip(session)
                divider
                nameRow(session.selected)
                windowStrip(session)
                divider
                footer(session)
            }
        }
        .frame(width: Self.cardSize.width, height: Self.cardSize.height, alignment: .top)
        .background(
            ZStack {
                VisualEffectView(material: .hudWindow, blendingMode: .behindWindow, state: .active)
                palette.backgroundOverlay
                if palette.showsBlueprintGrid { BlueprintGridView() }
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous)
                .strokeBorder(palette.borderColor, lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.42), radius: 16, x: 0, y: 10)
    }

    private var divider: some View {
        Rectangle().fill(palette.dividerColor).frame(height: 1)
    }

    // MARK: - Apps

    private func appStrip(_ session: SwitcherSession) -> some View {
        strip(scrollTo: session.selected.id, height: 78) {
            ForEach(session.apps) { app in
                appIcon(app, isSelected: app.id == session.selected.id)
                    .id(app.id)
                    .onTapGesture { switcher.choose(app: app.id) }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(app.isHidden ? "\(app.name), hidden" : app.name)
                    .accessibilityAddTraits(app.id == session.selected.id ? [.isButton, .isSelected] : .isButton)
            }
        }
    }

    private func appIcon(_ app: SwitcherApp, isSelected: Bool) -> some View {
        icon(app.id, size: 44)
            .opacity(app.isHidden || app.isQuitting ? 0.5 : 1)
            .frame(width: 56, height: 56)
            .background(highlight(isSelected, radius: 13))
            .overlay(alignment: .bottomTrailing) {
                if app.isHidden {
                    Image(systemName: "eye.slash.fill")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.black)
                        .frame(width: 18, height: 18)
                        .background(.white, in: Circle())
                }
            }
            .contentShape(Rectangle())
    }

    private func nameRow(_ app: SwitcherApp) -> some View {
        HStack(spacing: 8) {
            Text(app.name)
                .font(.system(size: 15, weight: .semibold, design: palette.fontDesign))
                .foregroundStyle(palette.primaryText)
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer(minLength: 8)
            if let note = note(app) {
                Text(note)
                    .font(.system(size: 11, weight: .semibold, design: palette.fontDesign))
                    .foregroundStyle(palette.secondaryText)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(palette.pillBackground, in: Capsule())
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 40)
    }

    private func note(_ app: SwitcherApp) -> String? {
        if app.isQuitting { return "Quitting…" }
        if app.isHidden { return "Hidden" }
        guard let count = app.windowTitles?.count, count > 0 else { return nil }
        return count == 1 ? "1 window" : "\(count) windows"
    }

    // MARK: - Windows

    @ViewBuilder
    private func windowStrip(_ session: SwitcherSession) -> some View {
        let app = session.selected
        if app.isHidden {
            message("This app is hidden. Switching to it shows it again.")
        } else if let titles = app.windowTitles {
            if titles.isEmpty {
                message("No open windows")
            } else {
                strip(scrollTo: session.highlightedWindow, height: 146, id: app.id) {
                    ForEach(Array(titles.enumerated()), id: \.offset) { index, title in
                        windowTile(title, app: app, isSelected: index == session.highlightedWindow)
                            .id(index)
                            .onTapGesture { switcher.choose(app: app.id, window: index) }
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(title)
                            .accessibilityAddTraits(index == session.highlightedWindow ? [.isButton, .isSelected] : .isButton)
                    }
                }
            }
        } else {
            Color.clear.frame(height: 146)
        }
    }

    /// A drawn window with the app icon. Real pictures would need the Screen Recording permission.
    private func windowTile(_ title: String, app: SwitcherApp, isSelected: Bool) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            VStack(spacing: 0) {
                HStack(spacing: 4) {
                    ForEach(0..<3, id: \.self) { _ in
                        Circle().fill(palette.secondaryText.opacity(0.6)).frame(width: 4, height: 4)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 6)
                .frame(height: 12)
                .background(palette.pillBackground)
                icon(app.id, size: 36)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(width: 128, height: 78)
            .background(palette.pillBackground)
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))

            Text(title)
                .font(.system(size: 12, design: palette.fontDesign))
                .foregroundStyle(palette.primaryText)
                .lineLimit(2)
                .frame(width: 128, height: 32, alignment: .topLeading)
        }
        .padding(6)
        .background(highlight(isSelected, radius: 10))
        .contentShape(Rectangle())
        .help(title)
    }

    private func message(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 13, design: palette.fontDesign))
            .foregroundStyle(palette.secondaryText)
            .frame(maxWidth: .infinity)
            .frame(height: 146)
    }

    // MARK: - Footer

    private func footer(_ session: SwitcherSession) -> some View {
        HStack(spacing: 14) {
            Spacer()
            if !session.selected.isHidden, (session.selected.windowTitles?.count ?? 0) > 1 { keyHint("↓", "Next window") }
            keyHint("H", session.selected.isHidden ? "Show" : "Hide")
            keyHint("Q", "Quit")
            keyHint("Esc", "Cancel")
        }
        .padding(.horizontal, 16)
        .frame(maxHeight: .infinity)
        .background(palette.footerBackground)
    }

    private func keyHint(_ key: String, _ label: String) -> some View {
        HStack(spacing: 4) {
            Text(key)
                .font(.system(size: 10, weight: .semibold, design: palette.theme == .retroTerminal ? .monospaced : .rounded))
                .padding(.horizontal, 5)
                .padding(.vertical, 2)
                .background(palette.pillBackground, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
            Text(label)
                .font(.system(size: 11, design: palette.fontDesign))
        }
        .foregroundStyle(palette.secondaryText)
    }

    // MARK: - Shared

    /// A row that stays centered while it fits and scrolls to the picked item when it does not.
    private func strip<ID: Hashable, Content: View>(
        scrollTo target: ID, height: CGFloat, id: Int32 = 0, @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 4) { content() }
                    .padding(.horizontal, 14)
                    .frame(minWidth: Self.cardSize.width)
            }
            .onAppear { proxy.scrollTo(target, anchor: .center) }
            .onChange(of: target) { _, new in proxy.scrollTo(new, anchor: .center) }
        }
        .id(id)
        .frame(height: height)
    }

    private func icon(_ pid: Int32, size: CGFloat) -> some View {
        Image(nsImage: switcher.icon(for: pid))
            .resizable()
            .interpolation(.high)
            .frame(width: size, height: size)
    }

    private func highlight(_ isSelected: Bool, radius: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(isSelected ? palette.selectionFill : .clear)
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(isSelected ? palette.selectionBorder : .clear, lineWidth: 1)
            )
    }
}
