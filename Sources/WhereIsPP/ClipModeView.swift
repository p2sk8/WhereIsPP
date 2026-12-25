import SwiftUI
import WhereIsPPCore

/// The clipboard history and the recent screenshots, side by side as two tabs.
struct ClipModeView: View {
    let viewModel: LauncherViewModel
    let tab: ClipTab

    private var palette: ThemePalette { viewModel.themeStore.palette }
    private var clipboard: ClipboardMonitor { viewModel.clipboard }

    var body: some View {
        VStack(spacing: 0) {
            header
            Rectangle().fill(palette.dividerColor.opacity(0.6)).frame(height: 1)
            Group {
                switch tab {
                case .history:
                    if clipboard.isEnabled { history } else { firstTimeScreen }
                case .screenshots:
                    screenshots
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(height: 368)
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 8) {
            Button { viewModel.exitClipMode() } label: {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.left").font(.system(size: 11, weight: .semibold))
                    Text("Back").font(font(12, .medium))
                }
                .foregroundStyle(palette.secondaryText)
            }
            .buttonStyle(.plain)
            .padding(.trailing, 6)

            ForEach(ClipTab.allCases, id: \.self) { choice in
                Button { if choice != tab { viewModel.enterClipMode(choice) } } label: {
                    Text(choice.title)
                        .font(font(12, .semibold))
                        .foregroundStyle(choice == tab ? palette.primaryText : palette.secondaryText)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(choice == tab ? palette.selectionFill : .clear, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(choice == tab ? .isSelected : [])
            }

            Spacer()

            if tab == .history && clipboard.isEnabled {
                headerButton(
                    clipboard.isPaused ? "Resume" : "Pause",
                    symbol: clipboard.isPaused ? "play.fill" : "pause.fill",
                    help: clipboard.isPaused ? "Save new copies again (⌘P)" : "Stop saving new copies (⌘P)"
                ) { viewModel.toggleClipPause() }

                if !clipboard.items.isEmpty {
                    headerButton(
                        viewModel.clipClearArmed ? "Delete all \(clipboard.items.count)?" : "Clear all",
                        symbol: "trash",
                        help: "Delete the whole history (⌘K twice)",
                        color: viewModel.clipClearArmed ? palette.errorColor : nil
                    ) { viewModel.clearClips() }
                }
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 38)
    }

    private func headerButton(
        _ title: String, symbol: String, help: String, color: Color? = nil, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: symbol).font(.system(size: 9, weight: .semibold))
                Text(title).font(font(11, .medium))
            }
            .foregroundStyle(color ?? palette.secondaryText)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(palette.pillBackground, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .help(help)
    }

    // MARK: - Clipboard history

    private var firstTimeScreen: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Keep a clipboard history?")
                .font(font(16, .semibold))
                .foregroundStyle(palette.primaryText)

            fact("tray.full", "Saves the text, links and images you copy, with the app and the time.")
            fact("clock", "Keeps the last 100 copies, for 7 days at most. Copies over 10 MB are skipped.")
            fact("lock", "Stays on this Mac, in a folder only your account can open. It is never sent anywhere.")
            fact("key", "Skips copies marked as secret and copies made in password apps. A password copied from another app, such as a browser page, can still be saved.")

            HStack(spacing: 10) {
                Button { clipboard.turnOn() } label: {
                    Text("Turn on history")
                        .font(font(13, .semibold))
                        .foregroundStyle(palette.primaryText)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(palette.selectionFill, in: Capsule())
                        .overlay(Capsule().strokeBorder(palette.selectionBorder, lineWidth: 1))
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)

                Text("You can pause it or delete everything at any time.")
                    .font(font(11.5))
                    .foregroundStyle(palette.secondaryText)
            }
            .padding(.top, 4)
        }
        .padding(.horizontal, 36)
    }

    private func fact(_ symbol: String, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(palette.secondaryText)
                .frame(width: 18)
            Text(text)
                .font(font(13))
                .foregroundStyle(palette.primaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder
    private var history: some View {
        let items = viewModel.clipItems
        VStack(spacing: 0) {
            if clipboard.isBlockedByMacOS {
                notice("macOS is blocking WhereIsPP from reading what you copy, so nothing new is saved.") {
                    viewModel.openPrivacySettings("Privacy_Pasteboard")
                }
            } else if clipboard.isPaused {
                Text("Paused. New copies are not saved.")
                    .font(font(11.5, .medium))
                    .foregroundStyle(palette.errorColor)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 18)
                    .padding(.top, 8)
            }

            if items.isEmpty {
                message(
                    symbol: "doc.on.clipboard",
                    title: clipboard.items.isEmpty ? "Nothing here yet" : "No matches",
                    detail: clipboard.items.isEmpty ? "Copy something in any app and it will show up here." : nil
                )
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 2) {
                            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                                clipRow(item, index: index, isSelected: index == viewModel.clipIndex)
                                    .id(item.id)
                            }
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                    }
                    .onChange(of: viewModel.clipIndex) { _, index in
                        if items.indices.contains(index) { proxy.scrollTo(items[index].id) }
                    }
                }
            }
        }
    }

    private func clipRow(_ item: ClipboardItem, index: Int, isSelected: Bool) -> some View {
        HStack(spacing: 11) {
            sourceIcon(item)

            VStack(alignment: .leading, spacing: 1) {
                Text(title(of: item))
                    .font(font(14, .medium))
                    .foregroundStyle(palette.primaryText)
                Text(detail(of: item))
                    .font(font(11.5))
                    .foregroundStyle(palette.secondaryText)
            }
            .lineLimit(1)

            Spacer(minLength: 8)

            if item.kind == .image {
                ThumbnailView(url: clipboard.store.contentURL(for: item.id), contentMode: .fill)
                    .frame(width: 56, height: 32)
                    .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 5, style: .continuous).strokeBorder(palette.borderColor, lineWidth: 0.75))
            }

            if isSelected {
                Button { viewModel.deleteClip(item) } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(palette.secondaryText)
                        .frame(width: 24, height: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("Delete this item (⌘D)")
                .accessibilityLabel("Delete this item")
            }

            if index < 9 {
                Text("⌘\(index + 1)")
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(isSelected ? palette.accent : palette.tertiaryText)
            }
        }
        .padding(.horizontal, 10)
        .frame(height: 46)
        .background(selection(isSelected))
        .contentShape(Rectangle())
        .onTapGesture { viewModel.copyClip(item) }
        .contextMenu {
            Button("Copy") { viewModel.copyClip(item) }
            Button("Delete", role: .destructive) { viewModel.deleteClip(item) }
        }
    }

    @ViewBuilder
    private func sourceIcon(_ item: ClipboardItem) -> some View {
        if let icon = item.sourceBundleID.flatMap(IconCache.shared.icon(forBundleID:)) {
            Image(nsImage: icon).resizable().interpolation(.high).frame(width: 28, height: 28)
        } else {
            Image(systemName: item.kind == .image ? "photo" : item.kind == .link ? "link" : "text.alignleft")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(palette.secondaryText)
                .frame(width: 28, height: 28)
                .background(palette.pillBackground, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
        }
    }

    private func title(of item: ClipboardItem) -> String {
        guard item.kind != .image else { return "Image" }
        return item.preview.prefix(200).split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    private func detail(of item: ClipboardItem) -> String {
        let size: String = switch item.kind {
        case .image: "\(item.pixelWidth) × \(item.pixelHeight)"
        case .link: "Link"
        case .text: item.characterCount == 1 ? "1 character" : "\(item.characterCount.formatted()) characters"
        }
        return "\(Self.time(item.copiedAt)) · \(size)"
    }

    // MARK: - Screenshots

    @ViewBuilder
    private var screenshots: some View {
        switch viewModel.screenshots {
        case nil:
            ProgressView().controlSize(.small)
        case .accessDenied(let folder):
            VStack(spacing: 10) {
                message(
                    symbol: "lock.fill",
                    title: "No access to your screenshot folder",
                    detail: "macOS is not letting WhereIsPP open \(display(folder)). Allow it in System Settings → Privacy & Security → Files & Folders, then open this again."
                )
                .frame(maxHeight: 170)
                Button("Open Privacy Settings") { viewModel.openFolderPrivacySettings() }
                    .controlSize(.regular)
            }
        case .failed(let folder):
            message(
                symbol: "folder.badge.questionmark",
                title: "Could not open the screenshot folder",
                detail: "macOS saves screenshots in \(display(folder)), but this folder is missing or cannot be read."
            )
        case .found(let all):
            let items = viewModel.screenshotItems
            if items.isEmpty {
                message(
                    symbol: "camera.viewfinder",
                    title: all.isEmpty ? "No screenshots yet" : "No matches",
                    detail: all.isEmpty ? "Take one with ⇧⌘4. New ones appear here from \(display(ScreenshotFinder.systemFolder()))." : nil
                )
            } else {
                screenshotGrid(items)
            }
        }
    }

    private func screenshotGrid(_ items: [ScreenshotItem]) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVGrid(
                    columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: LauncherViewModel.screenshotColumns),
                    spacing: 4
                ) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, shot in
                        screenshotTile(shot, isSelected: index == viewModel.clipIndex).id(shot.id)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
            }
            .onChange(of: viewModel.clipIndex) { _, index in
                if items.indices.contains(index) { proxy.scrollTo(items[index].id) }
            }
        }
    }

    private func screenshotTile(_ shot: ScreenshotItem, isSelected: Bool) -> some View {
        VStack(spacing: 4) {
            ThumbnailView(url: shot.url, contentMode: .fit)
                .frame(height: 76)
                .frame(maxWidth: .infinity)
                .background(palette.pillBackground, in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
            Text(Self.time(shot.takenAt))
                .font(font(11, .medium))
                .foregroundStyle(isSelected ? palette.primaryText : palette.secondaryText)
                .lineLimit(1)
        }
        .padding(5)
        .background(selection(isSelected))
        .contentShape(Rectangle())
        .onTapGesture { viewModel.copyScreenshot(shot) }
        .contextMenu {
            Button("Copy") { viewModel.copyScreenshot(shot) }
            Button("Show in Finder") { viewModel.showInFinder(shot) }
        }
        .help("Click to copy")
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Screenshot, \(Self.time(shot.takenAt))")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { viewModel.copyScreenshot(shot) }
    }

    // MARK: - Shared pieces

    private func message(symbol: String, title: String, detail: String?) -> some View {
        VStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 26, weight: .medium))
                .foregroundStyle(palette.tertiaryText)
            Text(title)
                .font(font(14, .semibold))
                .foregroundStyle(palette.primaryText)
            if let detail {
                Text(detail)
                    .font(font(12.5))
                    .foregroundStyle(palette.secondaryText)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 70)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func notice(_ text: String, action: @escaping () -> Void) -> some View {
        HStack(spacing: 10) {
            Text(text)
                .font(font(11.5, .medium))
                .foregroundStyle(palette.errorColor)
            Spacer(minLength: 0)
            Button("Open Settings", action: action).controlSize(.small)
        }
        .padding(.horizontal, 18)
        .padding(.top, 8)
    }

    private func selection(_ isSelected: Bool) -> some View {
        RoundedRectangle(cornerRadius: palette.rowCornerRadius, style: .continuous)
            .fill(isSelected ? palette.selectionFill : .clear)
            .overlay(
                RoundedRectangle(cornerRadius: palette.rowCornerRadius, style: .continuous)
                    .strokeBorder(isSelected ? palette.selectionBorder : .clear, lineWidth: 1)
            )
    }

    private func font(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: palette.fontDesign)
    }

    private func display(_ folder: URL) -> String {
        (folder.path as NSString).abbreviatingWithTildeInPath
    }

    static func time(_ date: Date) -> String {
        let time = date.formatted(date: .omitted, time: .shortened)
        if Calendar.current.isDateInToday(date) { return "Today \(time)" }
        if Calendar.current.isDateInYesterday(date) { return "Yesterday \(time)" }
        return "\(date.formatted(.dateTime.day().month(.abbreviated))) \(time)"
    }
}
