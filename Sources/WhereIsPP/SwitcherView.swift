import AppKit
import SwiftUI
import WhereIsPPCore

/// App icons in one or more rows, with the windows of the picked app below.
struct SwitcherView: View {
    let switcher: AppSwitcher

    private var layout: SwitcherLayout { switcher.layout }
    private var palette: ThemePalette { switcher.themeStore.palette }

    var body: some View {
        ZStack(alignment: .top) {
            card
                .padding(.top, SwitcherLayout.topInset)
                .padding(.horizontal, SwitcherLayout.sideInset)
            if switcher.themeStore.showMascot {
                MascotView(pose: .keyboardGremlin, isStreamingAI: false, isVisible: switcher.isPanelVisible)
                    .frame(width: 132, height: 80)
                    .frame(maxWidth: .infinity, alignment: .topTrailing)
                    .padding(.top, 6)
                    .padding(.trailing, SwitcherLayout.sideInset + 14)
            }
        }
        .frame(width: layout.panelSize.width, height: layout.panelSize.height, alignment: .top)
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
        .frame(width: layout.cardSize.width, height: layout.cardSize.height, alignment: .top)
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
        let rows = stride(from: 0, to: session.apps.count, by: layout.columns).map {
            Array(session.apps[$0..<min($0 + layout.columns, session.apps.count)])
        }
        return VStack(spacing: SwitcherLayout.spacing) {
            ForEach(rows, id: \.first?.id) { row in
                HStack(spacing: SwitcherLayout.spacing) {
                    ForEach(row) { app in
                        appIcon(app, isSelected: app.id == session.selected.id)
                            .onTapGesture { switcher.choose(app: app.id) }
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(app.isHidden ? "\(app.name), hidden" : app.name)
                            .accessibilityAddTraits(app.id == session.selected.id ? [.isButton, .isSelected] : .isButton)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: layout.appStripHeight)
    }

    private func appIcon(_ app: SwitcherApp, isSelected: Bool) -> some View {
        let badge = max(14, (layout.cellSize * 0.32).rounded())
        return icon(app.id, size: layout.iconSize)
            .opacity(app.isHidden || app.isQuitting ? 0.5 : 1)
            .frame(width: layout.cellSize, height: layout.cellSize)
            .background(highlight(isSelected, radius: (layout.cellSize * 0.23).rounded()))
            .overlay(alignment: .bottomTrailing) {
                if app.isHidden {
                    Image(systemName: "eye.slash.fill")
                        .font(.system(size: badge / 2, weight: .semibold))
                        .foregroundStyle(.black)
                        .frame(width: badge, height: badge)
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
        .frame(height: SwitcherLayout.nameHeight)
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
                strip(scrollTo: session.highlightedWindow, height: SwitcherLayout.windowStripHeight, id: app.id) {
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
            Color.clear.frame(height: SwitcherLayout.windowStripHeight)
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
            .frame(height: SwitcherLayout.windowStripHeight)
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
                HStack(spacing: SwitcherLayout.spacing) { content() }
                    .padding(.horizontal, SwitcherLayout.sidePadding)
                    .frame(minWidth: layout.cardSize.width)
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
