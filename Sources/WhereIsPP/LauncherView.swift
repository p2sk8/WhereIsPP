import AppKit
import SwiftUI
import WhereIsPPCore

struct LauncherTextField: NSViewRepresentable {
    @Binding var text: String
    let placeholder: String
    let palette: ThemePalette
    let focusTrigger: Int

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeNSView(context: Context) -> NSTextField {
        let field = NSTextField()
        field.isBordered = false
        field.isBezeled = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.lineBreakMode = .byTruncatingTail
        field.usesSingleLineMode = true
        field.cell?.sendsActionOnEndEditing = false
        field.delegate = context.coordinator
        applyStyle(to: field)
        return field
    }

    func updateNSView(_ nsView: NSTextField, context: Context) {
        applyStyle(to: nsView)

        if nsView.stringValue != text {
            nsView.stringValue = text
            if let editor = nsView.currentEditor() {
                editor.selectedRange = NSRange(location: nsView.stringValue.utf16.count, length: 0)
            }
        }
        if context.coordinator.lastFocusTrigger != focusTrigger {
            context.coordinator.lastFocusTrigger = focusTrigger
            DispatchQueue.main.async {
                nsView.window?.makeFirstResponder(nsView)
                if let editor = nsView.currentEditor() as? NSTextView {
                    editor.insertionPointColor = palette.inputCursorNSColor
                    // Select restored query so user can see previous results or start typing immediately to replace
                    if !nsView.stringValue.isEmpty {
                        editor.selectedRange = NSRange(location: 0, length: nsView.stringValue.utf16.count)
                    } else {
                        editor.selectedRange = NSRange(location: 0, length: 0)
                    }
                }
            }
        }
    }

    private func applyStyle(to field: NSTextField) {
        let font: NSFont = palette.usesMonospaceInput
            ? NSFont.monospacedSystemFont(ofSize: 18, weight: .regular)
            : NSFont.systemFont(ofSize: 20, weight: .regular)

        field.font = font
        field.textColor = palette.inputTextNSColor
        field.placeholderAttributedString = NSAttributedString(
            string: placeholder,
            attributes: [
                .foregroundColor: palette.inputPlaceholderNSColor,
                .font: font
            ]
        )
        if let editor = field.currentEditor() as? NSTextView {
            editor.insertionPointColor = palette.inputCursorNSColor
        }
    }

    final class Coordinator: NSObject, NSTextFieldDelegate {
        var parent: LauncherTextField
        var lastFocusTrigger: Int = -1

        init(_ parent: LauncherTextField) {
            self.parent = parent
        }

        func controlTextDidChange(_ obj: Notification) {
            guard let field = obj.object as? NSTextField else { return }
            parent.text = field.stringValue
        }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
            if commandSelector == #selector(NSResponder.moveUp(_:))
                || commandSelector == #selector(NSResponder.moveDown(_:))
                || commandSelector == #selector(NSResponder.insertNewline(_:))
                || commandSelector == #selector(NSResponder.insertTab(_:))
                || commandSelector == #selector(NSResponder.cancelOperation(_:)) {
                return true
            }
            return false
        }
    }
}

struct LauncherView: View {
    @Bindable var viewModel: LauncherViewModel
    let focusTrigger: Int

    private var palette: ThemePalette {
        viewModel.themeStore.palette
    }

    var body: some View {
        let placement = viewModel.effectiveMascotPlacement

        ZStack(alignment: .top) {
            // Launcher card centered horizontally with transparent headroom for the animated mini character
            launcherCard
                .overlay(alignment: mascotAlignment(for: placement.position)) {
                    if viewModel.themeStore.showMascot {
                        mascotSticker(for: placement)
                    }
                }
                .padding(.top, LauncherPanel.topMascotInset)
                .padding(.horizontal, LauncherPanel.sideInset)
                .padding(.bottom, viewModel.bottomInset)
        }
        .frame(width: LauncherPanel.panelWidth, alignment: .top)
        .background(Color.clear)
        .preferredColorScheme(palette.colorScheme)
    }

    private func mascotAlignment(for position: MascotPosition) -> Alignment {
        switch position {
        case .topLeft: return .topLeading
        case .topCenter: return .top
        case .topRight: return .topTrailing
        case .leftSide: return .topLeading
        case .rightSide: return .topTrailing
        case .bottomLeft: return .bottomLeading
        case .bottomCenter: return .bottom
        case .bottomRight: return .bottomTrailing
        }
    }

    private func mascotBaseSize(for pose: MascotPose) -> CGSize {
        switch pose {
        case .skateboardCruiser: return CGSize(width: 132, height: 86)
        case .keyboardGremlin: return CGSize(width: 132, height: 80)
        case .peekingEdge: return CGSize(width: 122, height: 82)
        case .sideClinger: return CGSize(width: 60, height: 96)
        case .magnifyingScout, .sleepyNap, .coolShades, .thumbsUp, .icedCoffee:
            return CGSize(width: 128, height: 84)
        }
    }

    private func mascotOffset(for placement: MascotPlacement, renderedSize: CGSize) -> CGSize {
        let horizontalCornerInset: CGFloat = 24
        let edgeOverlap: CGFloat = {
            switch placement.pose {
            case .sideClinger:
                return 12
            case .skateboardCruiser:
                return 4
            case .peekingEdge:
                switch placement.position.edge {
                case .bottom: return 2
                case .left, .right: return 3
                case .top: return 5
                }
            default:
                return 6
            }
        }()

        switch placement.position {
        case .topLeft:
            return CGSize(width: horizontalCornerInset, height: -(renderedSize.height - edgeOverlap))
        case .topCenter:
            return CGSize(width: 0, height: -(renderedSize.height - edgeOverlap))
        case .topRight:
            return CGSize(width: -horizontalCornerInset, height: -(renderedSize.height - edgeOverlap))
        case .leftSide:
            let topDrop: CGFloat = placement.pose == .sideClinger ? 6 : 12
            return CGSize(width: -(renderedSize.width - edgeOverlap), height: topDrop)
        case .rightSide:
            let topDrop: CGFloat = placement.pose == .sideClinger ? 6 : 12
            return CGSize(width: renderedSize.width - edgeOverlap, height: topDrop)
        case .bottomLeft:
            return CGSize(width: horizontalCornerInset, height: renderedSize.height - edgeOverlap)
        case .bottomCenter:
            return CGSize(width: 0, height: renderedSize.height - edgeOverlap)
        case .bottomRight:
            return CGSize(width: -horizontalCornerInset, height: renderedSize.height - edgeOverlap)
        }
    }

    @ViewBuilder
    private func mascotSticker(for placement: MascotPlacement) -> some View {
        let base = mascotBaseSize(for: placement.pose)
        let rotation = placement.rotationDegrees
        let swapped = abs(rotation) == 90
        let renderedSize = swapped ? CGSize(width: base.height, height: base.width) : base
        let offset = mascotOffset(for: placement, renderedSize: renderedSize)

        MascotView(
            pose: placement.pose,
            mirrored: placement.isMirrored,
            isStreamingAI: viewModel.isStreamingAI,
            isVisible: viewModel.isPanelVisible
        )
        .frame(width: base.width, height: base.height)
        .rotationEffect(.degrees(rotation))
        .frame(width: renderedSize.width, height: renderedSize.height)
        .offset(x: offset.width, y: offset.height)
        .allowsHitTesting(false)
    }

    private var launcherCard: some View {
        VStack(spacing: 0) {
            searchBar

            if viewModel.isInAIMode {
                themeDivider
                aiChatView
                themeDivider
                footerBar
            } else if viewModel.isInVocabMode {
                themeDivider
                vocabModeView
                themeDivider
                footerBar
            } else if let tab = viewModel.clipTab {
                themeDivider
                ClipModeView(viewModel: viewModel, tab: tab)
                themeDivider
                footerBar
            } else if let expanded = viewModel.expandedDictionary {
                themeDivider
                expandedDictionaryView(expanded)
                themeDivider
                footerBar
            } else if !viewModel.results.isEmpty {
                themeDivider
                resultsList
                themeDivider
                footerBar
            }
        }
        .frame(width: LauncherPanel.cardWidth)
        .background(
            ZStack {
                VisualEffectView(material: .hudWindow, blendingMode: .behindWindow, state: .active)
                palette.backgroundOverlay
                if palette.showsBlueprintGrid {
                    BlueprintGridView()
                }
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous)
                .strokeBorder(palette.borderColor, lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.42), radius: 16, x: 0, y: 10)
    }

    private var themeDivider: some View {
        Rectangle()
            .fill(palette.dividerColor)
            .frame(height: 1)
    }

    // MARK: - Search / Prompt Bar

    private var searchBar: some View {
        HStack(spacing: 12) {
            if viewModel.isInAIMode {
                Image(systemName: "sparkles")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(palette.aiAccent)
            } else if viewModel.isInVocabMode {
                Image(systemName: "character.book.closed.fill")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(palette.accent)
            } else if let tab = viewModel.clipTab {
                Image(systemName: tab.symbolName)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(palette.accent)
            } else if palette.theme == .retroTerminal {
                Text(">_")
                    .font(.system(size: 16, weight: .bold, design: .monospaced))
                    .foregroundStyle(palette.accent)
            } else {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(palette.secondaryText)
            }

            LauncherTextField(
                text: $viewModel.query,
                placeholder: viewModel.isInAIMode
                    ? (viewModel.aiMessages.isEmpty
                        ? "Ask \(viewModel.activeAIProviderName) anything…"
                        : "Ask a follow-up…")
                    : viewModel.isInVocabMode
                        ? "Search another word in In My Life…"
                        : viewModel.clipTab == .history
                            ? "Search your clipboard history…"
                            : viewModel.clipTab == .screenshots
                                ? "Search screenshots by file name…"
                                : "Search apps, files, settings, math, or /…",
                palette: palette,
                focusTrigger: focusTrigger
            )
            .frame(height: 28)

            if let toast = viewModel.toastMessage {
                Text(toast)
                    .font(.system(size: 11, weight: .medium, design: palette.fontDesign))
                    .foregroundStyle(palette.primaryText)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(palette.selectionFill, in: Capsule())
                    .overlay(Capsule().strokeBorder(palette.selectionBorder, lineWidth: 1))
                    .transition(.opacity)
            } else if viewModel.isStreamingAI {
                Button {
                    viewModel.stopStreamingAI()
                } label: {
                    HStack(spacing: 5) {
                        ProgressView()
                            .controlSize(.small)
                            .scaleEffect(0.75)
                        Text("Stop")
                            .font(.system(size: 11, weight: .medium, design: palette.fontDesign))
                    }
                    .foregroundStyle(palette.secondaryText)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(palette.pillBackground, in: Capsule())
                }
                .buttonStyle(.plain)
            } else if !viewModel.query.isEmpty {
                Button {
                    viewModel.query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 15))
                        .foregroundStyle(palette.secondaryText)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 18)
        .frame(height: 56)
    }

    // MARK: - Results List

    private var resultsList: some View {
        ScrollViewReader { proxy in
            ScrollView(.vertical, showsIndicators: true) {
                LazyVStack(alignment: .leading, spacing: 2) {
                    ForEach(Array(viewModel.results.enumerated()), id: \.element.id) { index, item in
                        if shouldShowSectionHeader(at: index) {
                            sectionHeader(for: item, at: index)
                        }

                        rowView(for: item, index: index, isSelected: index == viewModel.selectedIndex)
                            .id(item.id)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                viewModel.selectRow(index)
                                viewModel.activate(item, alternate: false)
                            }
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
            }
            .frame(maxHeight: 410)
            .onChange(of: viewModel.selectedIndex) { _, newIndex in
                if viewModel.results.indices.contains(newIndex) {
                    withAnimation(.easeOut(duration: 0.1)) {
                        proxy.scrollTo(viewModel.results[newIndex].id, anchor: .center)
                    }
                }
            }
        }
    }

    private func shouldShowSectionHeader(at index: Int) -> Bool {
        if viewModel.isShowingRecentApps {
            return viewModel.isHomeSectionStart(index)
        }
        let current = viewModel.results[index]
        switch current {
        case .command:
            if index == 0 { return true }
            if case .command = viewModel.results[index - 1] { return false }
            return true
        case .themeOption:
            if index == 0 { return true }
            if case .themeOption = viewModel.results[index - 1] { return false }
            return true
        case .agentUsage:
            if index == 0 { return true }
            if case .agentUsage = viewModel.results[index - 1] { return false }
            return true
        case .recentSearch:
            if index == 0 { return true }
            if case .recentSearch = viewModel.results[index - 1] { return false }
            return true
        case .calculator:
            return false
        case .app:
            if index == 0 { return true }
            if case .app = viewModel.results[index - 1] { return false }
            return true
        case .setting:
            if index == 0 { return true }
            if case .setting = viewModel.results[index - 1] { return false }
            return true
        case .file:
            if index == 0 { return true }
            if case .file = viewModel.results[index - 1] { return false }
            return true
        case .screenshot:
            if index == 0 { return true }
            if case .screenshot = viewModel.results[index - 1] { return false }
            return true
        case .dictionary:
            if index == 0 { return true }
            if case .dictionary = viewModel.results[index - 1] { return false }
            return true
        }
    }

    private func sectionHeader(for item: SearchResult, at index: Int) -> some View {
        let title: String = {
            if viewModel.isShowingRecentApps {
                if case .screenshot = item { return "Recent screenshot" }
                return index < viewModel.mostUsedCount ? "Most used" : "Recent"
            }
            switch item {
            case .command: return "Commands"
            case .themeOption: return "Themes"
            case .agentUsage: return "AI usage"
            case .recentSearch: return "Recent"
            case .calculator: return "Calculator"
            case .app: return "Applications"
            case .setting: return "System Settings"
            case .file: return "Files & Folders"
            case .screenshot: return "Recent screenshot"
            case .dictionary: return "Dictionary"
            }
        }()

        return Text(title)
            .font(.system(size: 10.5, weight: .semibold, design: palette.fontDesign))
            .foregroundStyle(palette.tertiaryText)
            .textCase(.uppercase)
            .padding(.horizontal, 10)
            .padding(.top, 6)
            .padding(.bottom, 2)
    }

    @ViewBuilder
    private func rowView(for item: SearchResult, index: Int, isSelected: Bool) -> some View {
        switch item {
        case .command(let action):
            commandRow(action, isSelected: isSelected)
        case .themeOption(let theme):
            themeRow(theme, isSelected: isSelected)
        case .agentUsage(let limit):
            agentUsageRow(limit, isSelected: isSelected)
        case .recentSearch(let recent):
            recentSearchRow(recent, index: index, isSelected: isSelected)
        case .calculator(let math):
            calculatorRow(math, isSelected: isSelected)
        case .app(let app, _):
            appRow(app, index: index, isSelected: isSelected)
        case .setting(let pane, _):
            settingRow(pane, index: index, isSelected: isSelected)
        case .file(let item, _):
            fileRow(item, index: index, isSelected: isSelected)
        case .screenshot(let shot):
            screenshotRow(shot, index: index, isSelected: isSelected)
        case .dictionary(let entry):
            dictionaryRow(entry, isSelected: isSelected)
        }
    }

    private func commandRow(_ action: SlashCommandAction, isSelected: Bool) -> some View {
        HStack(spacing: 12) {
            Image(systemName: action.definition.symbolName)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(isSelected ? palette.accent : palette.secondaryText)
                .frame(width: 28, height: 28)
                .background(
                    palette.pillBackground,
                    in: RoundedRectangle(cornerRadius: 7, style: .continuous)
                )

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(action.definition.trigger)
                        .font(.system(size: 14, weight: .semibold, design: .monospaced))
                        .foregroundStyle(palette.primaryText)

                    if action.definition.kind == .ai || action.definition.kind == .chat {
                        Text(viewModel.activeAIProviderName)
                            .font(.system(size: 10, weight: .semibold, design: palette.fontDesign))
                            .foregroundStyle(palette.secondaryText)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(palette.pillBackground, in: Capsule())
                    } else if action.definition.kind == .vocab || action.definition.kind == .learn {
                        Text("In My Life")
                            .font(.system(size: 10, weight: .semibold, design: palette.fontDesign))
                            .foregroundStyle(palette.secondaryText)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(palette.pillBackground, in: Capsule())
                    }
                }

                Text(commandSubtitle(for: action))
                    .font(.system(size: 12, design: palette.fontDesign))
                    .foregroundStyle(palette.secondaryText)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            Text(commandBadge(for: action))
                .font(.system(size: 11, weight: .medium, design: palette.fontDesign))
                .foregroundStyle(palette.secondaryText)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(selectionBackground(isSelected: isSelected))
    }

    private func themeRow(_ theme: AppTheme, isSelected: Bool) -> some View {
        let preview = ThemePalette.palette(for: theme)
        let isActive = viewModel.themeStore.selectedTheme == theme

        return HStack(spacing: 12) {
            HStack(spacing: 3) {
                ForEach(Array(preview.swatches.prefix(3).enumerated()), id: \.offset) { _, swatch in
                    Circle()
                        .fill(swatch)
                        .frame(width: 10, height: 10)
                        .overlay(Circle().strokeBorder(Color.white.opacity(0.25), lineWidth: 0.6))
                }
            }
            .padding(.horizontal, 7)
            .padding(.vertical, 8)
            .background(palette.pillBackground, in: RoundedRectangle(cornerRadius: 7, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(theme.displayName)
                    .font(.system(size: 14, weight: .semibold, design: palette.fontDesign))
                    .foregroundStyle(palette.primaryText)

                Text(theme.subtitle)
                    .font(.system(size: 12, design: palette.fontDesign))
                    .foregroundStyle(palette.secondaryText)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            if isActive {
                Label("Active", systemImage: "checkmark.circle.fill")
                    .font(.system(size: 11, weight: .semibold, design: palette.fontDesign))
                    .foregroundStyle(palette.accent)
            } else {
                Text("⏎ Apply")
                    .font(.system(size: 11, weight: .medium, design: palette.fontDesign))
                    .foregroundStyle(palette.secondaryText)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(selectionBackground(isSelected: isSelected))
    }

    private func agentUsageRow(_ limit: AgentUsageLimit, isSelected: Bool) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "gauge.with.dots.needle.33percent")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(isSelected ? palette.accent : palette.secondaryText)
                .frame(width: 28, height: 28)
                .background(
                    palette.pillBackground,
                    in: RoundedRectangle(cornerRadius: 7, style: .continuous)
                )

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(limit.title)
                        .font(.system(size: 14, weight: .semibold, design: palette.fontDesign))
                        .foregroundStyle(palette.primaryText)

                    if let limitName = limit.limitName {
                        Text(limitName)
                            .font(.system(size: 10, weight: .semibold, design: palette.fontDesign))
                            .foregroundStyle(palette.secondaryText)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(palette.pillBackground, in: Capsule())
                    }
                }

                Text(limit.detail())
                    .font(.system(size: 12, design: palette.fontDesign))
                    .foregroundStyle(palette.secondaryText)
            }
            .lineLimit(1)

            Spacer(minLength: 8)

            ZStack(alignment: .leading) {
                Capsule().fill(palette.pillBackground)
                if let percent = limit.percent {
                    Capsule()
                        .fill(agentUsageColor(limit.level))
                        .frame(width: 130 * CGFloat(percent) / 100)
                }
            }
            .frame(width: 130, height: 6)

            Text(limit.percentText)
                .font(.system(size: 14, weight: .semibold, design: palette.fontDesign))
                .monospacedDigit()
                .foregroundStyle(palette.primaryText)
                .frame(width: 44, alignment: .trailing)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(selectionBackground(isSelected: isSelected))
        .accessibilityElement(children: .combine)
    }

    private func agentUsageColor(_ level: AgentUsageLimit.Level) -> Color {
        switch level {
        case .normal: return .blue
        case .warning: return .yellow
        case .critical: return .red
        }
    }

    private func recentSearchRow(_ item: RecentSearchItem, index: Int, isSelected: Bool) -> some View {
        HStack(spacing: 11) {
            Image(systemName: item.symbolName)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(isSelected ? palette.accent : palette.secondaryText)
                .frame(width: 28, height: 28)
                .background(
                    palette.pillBackground,
                    in: RoundedRectangle(cornerRadius: 7, style: .continuous)
                )

            VStack(alignment: .leading, spacing: 1) {
                Text(item.query)
                    .font(.system(size: 14, weight: .medium, design: palette.fontDesign))
                    .foregroundStyle(palette.primaryText)
                    .lineLimit(1)

                Text(item.subtitle)
                    .font(.system(size: 11.5, design: palette.fontDesign))
                    .foregroundStyle(palette.secondaryText)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            if index < 9 {
                Text("⌘\(index + 1)")
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(isSelected ? palette.accent : palette.tertiaryText)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(selectionBackground(isSelected: isSelected))
    }

    private func commandSubtitle(for action: SlashCommandAction) -> String {
        if !action.argument.isEmpty {
            switch action.definition.kind {
            case .learn:
                return "Save \"\(action.argument)\" to Learning in In My Life"
            case .vocab:
                return "Look up \"\(action.argument)\" in In My Life"
            case .clip:
                return "Search your clipboard history for \"\(action.argument)\""
            case .shots:
                return "Search screenshots for \"\(action.argument)\""
            default:
                return "Ask \(viewModel.activeAIProviderName): \"\(action.argument)\""
            }
        }
        return action.definition.subtitle
    }

    private func commandBadge(for action: SlashCommandAction) -> String {
        if !action.argument.isEmpty {
            switch action.definition.kind {
            case .learn: return "⏎ Save"
            case .vocab, .clip, .shots: return "⏎ Search"
            default: return "⏎ Send"
            }
        }
        if action.isAutocompleteOnly {
            return "Tab"
        }
        return "⏎ Open"
    }

    private func calculatorRow(_ math: MathResult, isSelected: Bool) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "equal.circle.fill")
                .font(.system(size: 22))
                .foregroundStyle(isSelected ? palette.calculatorAccent : palette.secondaryText)

            VStack(alignment: .leading, spacing: 2) {
                Text(math.expression)
                    .font(.system(size: 12, weight: .regular, design: palette.fontDesign))
                    .foregroundStyle(palette.secondaryText)
                    .lineLimit(1)
                Text("Calculator")
                    .font(.system(size: 10, weight: .medium, design: palette.fontDesign))
                    .foregroundStyle(palette.tertiaryText)
            }

            Spacer(minLength: 12)

            Text(math.formattedValue)
                .font(.system(size: 24, weight: .semibold, design: palette.theme == .retroTerminal ? .monospaced : .rounded))
                .foregroundStyle(palette.theme == .nativeGlass ? palette.primaryText : palette.calculatorAccent)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(selectionBackground(isSelected: isSelected))
    }

    private func appRow(_ app: AppItem, index: Int, isSelected: Bool) -> some View {
        HStack(spacing: 11) {
            Image(nsImage: IconCache.shared.icon(for: app.path))
                .resizable()
                .interpolation(.high)
                .frame(width: 28, height: 28)

            VStack(alignment: .leading, spacing: 1) {
                Text(app.name)
                    .font(.system(size: 14, weight: .medium, design: palette.fontDesign))
                    .foregroundStyle(palette.primaryText)
                    .lineLimit(1)

                if let parentHint = appParentHint(for: app.path) {
                    Text(parentHint)
                        .font(.system(size: 11, design: palette.fontDesign))
                        .foregroundStyle(palette.tertiaryText)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 8)

            if index < 9 {
                Text("⌘\(index + 1)")
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(isSelected ? palette.accent : palette.tertiaryText)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(selectionBackground(isSelected: isSelected))
    }

    private func appParentHint(for path: String) -> String? {
        if path.hasPrefix("/System/Applications/Utilities/") || path.hasPrefix("/Applications/Utilities/") {
            return "Utilities"
        }
        return nil
    }

    private func settingRow(_ pane: SettingsPaneItem, index: Int, isSelected: Bool) -> some View {
        HStack(spacing: 11) {
            Image(systemName: pane.symbolName)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(isSelected ? palette.accent : palette.secondaryText)
                .frame(width: 28, height: 28)
                .background(
                    palette.pillBackground,
                    in: RoundedRectangle(cornerRadius: 7, style: .continuous)
                )

            VStack(alignment: .leading, spacing: 1) {
                Text(pane.title)
                    .font(.system(size: 14, weight: .medium, design: palette.fontDesign))
                    .foregroundStyle(palette.primaryText)
                    .lineLimit(1)

                Text(pane.subtitle)
                    .font(.system(size: 11.5, design: palette.fontDesign))
                    .foregroundStyle(palette.secondaryText)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            if index < 9 {
                Text("⌘\(index + 1)")
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(isSelected ? palette.accent : palette.tertiaryText)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(selectionBackground(isSelected: isSelected))
    }

    private func fileRow(_ item: FileItem, index: Int, isSelected: Bool) -> some View {
        HStack(spacing: 11) {
            Image(nsImage: IconCache.shared.icon(for: item.path))
                .resizable()
                .interpolation(.high)
                .frame(width: 26, height: 26)

            VStack(alignment: .leading, spacing: 1) {
                Text(item.name)
                    .font(.system(size: 14, weight: .medium, design: palette.fontDesign))
                    .foregroundStyle(palette.primaryText)
                    .lineLimit(1)

                Text(item.displayParentPath())
                    .font(.system(size: 11.5, design: palette.fontDesign))
                    .foregroundStyle(palette.secondaryText)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            Spacer(minLength: 8)

            if index < 9 {
                Text("⌘\(index + 1)")
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(isSelected ? palette.accent : palette.tertiaryText)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(selectionBackground(isSelected: isSelected))
    }

    private func screenshotRow(_ shot: ScreenshotItem, index: Int, isSelected: Bool) -> some View {
        HStack(spacing: 11) {
            ZStack {
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(palette.pillBackground)
                Image(systemName: "camera.viewfinder")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(palette.tertiaryText)
                ThumbnailView(url: shot.url, contentMode: .fill)
            }
            .frame(width: 44, height: 28)
            .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .strokeBorder(palette.borderColor, lineWidth: 0.75)
            )

            VStack(alignment: .leading, spacing: 1) {
                Text(shot.url.lastPathComponent)
                    .font(.system(size: 14, weight: .medium, design: palette.fontDesign))
                    .foregroundStyle(palette.primaryText)
                    .lineLimit(1)
                    .truncationMode(.middle)

                Text(ClipModeView.time(shot.takenAt))
                    .font(.system(size: 11.5, design: palette.fontDesign))
                    .foregroundStyle(palette.secondaryText)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            if index < 9 {
                Text("⌘\(index + 1)")
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(isSelected ? palette.accent : palette.tertiaryText)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(selectionBackground(isSelected: isSelected))
        .contextMenu {
            Button("Copy") { viewModel.copyScreenshot(shot) }
            Button("Show in Finder") { viewModel.showInFinder(shot) }
        }
    }

    private func dictionaryRow(_ entry: DictionaryEntry, isSelected: Bool) -> some View {
        HStack(alignment: .top, spacing: 11) {
            Image(systemName: "book.closed.fill")
                .font(.system(size: 18))
                .foregroundStyle(isSelected ? palette.accent : palette.secondaryText)
                .frame(width: 28, height: 28)
                .padding(.top, 1)

            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(entry.word)
                        .font(.system(size: 14, weight: .semibold, design: palette.fontDesign))
                        .foregroundStyle(palette.primaryText)

                    if let phonetic = entry.phonetic {
                        Text(phonetic)
                            .font(.system(size: 12, design: palette.fontDesign))
                            .foregroundStyle(palette.secondaryText)
                    }
                }

                Text(entry.summary)
                    .font(.system(size: 12.5, design: palette.fontDesign))
                    .foregroundStyle(palette.secondaryText)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 6)

            if let cartoon = CartoonCache.shared.image(for: entry.word) {
                Image(nsImage: cartoon)
                    .resizable()
                    .aspectRatio(16.0 / 9.0, contentMode: .fill)
                    .frame(width: 80, height: 45)
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .strokeBorder(palette.borderColor, lineWidth: 0.75)
                    )
            }

            Image(systemName: "chevron.right")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(palette.tertiaryText)
                .padding(.top, 6)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(selectionBackground(isSelected: isSelected))
    }

    // MARK: - AI Chat View

    private var aiChatView: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Button {
                    viewModel.exitAIMode()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 11, weight: .semibold))
                        Text("Back")
                            .font(.system(size: 12, weight: .medium, design: palette.fontDesign))
                    }
                    .foregroundStyle(palette.secondaryText)
                }
                .buttonStyle(.plain)

                Spacer()

                Text("\(viewModel.activeAIProviderName) · \(viewModel.aiSettings.model(for: viewModel.aiSettings.selectedProvider))")
                    .font(.system(size: 11, weight: .medium, design: palette.fontDesign))
                    .foregroundStyle(palette.secondaryText)

                Button {
                    viewModel.openAISettingsFromPanel()
                } label: {
                    Image(systemName: "gearshape")
                        .font(.system(size: 12))
                        .foregroundStyle(palette.secondaryText)
                }
                .buttonStyle(.plain)
                .help("AI Settings")
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 9)

            themeDivider.opacity(0.6)

            ScrollViewReader { proxy in
                ScrollView(.vertical, showsIndicators: true) {
                    VStack(alignment: .leading, spacing: 12) {
                        if viewModel.aiMessages.isEmpty && viewModel.aiError == nil {
                            VStack(spacing: 6) {
                                Image(systemName: "sparkles")
                                    .font(.system(size: 24))
                                    .foregroundStyle(palette.aiAccent)
                                Text("Type a message above and press ⏎")
                                    .font(.system(size: 13, design: palette.fontDesign))
                                    .foregroundStyle(palette.secondaryText)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.top, 90)
                        }

                        ForEach(viewModel.aiMessages) { message in
                            aiMessageBubble(message)
                                .id(message.id)
                        }

                        if let errorText = viewModel.aiError {
                            VStack(alignment: .leading, spacing: 8) {
                                Label(errorText, systemImage: "exclamationmark.triangle.fill")
                                    .font(.system(size: 12.5, design: palette.fontDesign))
                                    .foregroundStyle(palette.errorColor)
                                    .textSelection(.enabled)

                                if let retry = viewModel.aiRetry {
                                    Button("Try Again", action: retry)
                                        .buttonStyle(.borderedProminent)
                                        .controlSize(.small)
                                } else {
                                    Button("Open AI Settings") {
                                        viewModel.openAISettingsFromPanel()
                                    }
                                    .buttonStyle(.borderedProminent)
                                    .controlSize(.small)
                                }
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                palette.errorColor.opacity(0.12),
                                in: RoundedRectangle(cornerRadius: palette.rowCornerRadius, style: .continuous)
                            )
                            .id("ai-error")
                        }

                        Color.clear
                            .frame(height: 1)
                            .id("ai-bottom")
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                }
                .onChange(of: viewModel.aiMessages.last?.content) { _, _ in
                    proxy.scrollTo("ai-bottom", anchor: .bottom)
                }
                .onChange(of: viewModel.aiMessages.count) { _, _ in
                    proxy.scrollTo("ai-bottom", anchor: .bottom)
                }
            }
        }
        .frame(height: 370)
    }

    private func aiMessageBubble(_ message: AIMessage) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(message.role == .user ? "You" : viewModel.activeAIProviderName)
                .font(.system(size: 10.5, weight: .semibold, design: palette.fontDesign))
                .foregroundStyle(message.role == .user ? palette.secondaryText : palette.aiAccent)
                .textCase(.uppercase)

            if message.content.isEmpty && viewModel.isStreamingAI {
                HStack(spacing: 6) {
                    ProgressView()
                        .controlSize(.small)
                        .scaleEffect(0.7)
                    Text("Thinking…")
                        .font(.system(size: 13, design: palette.fontDesign))
                        .foregroundStyle(palette.secondaryText)
                }
            } else {
                Text(localizedMarkdown(message.content))
                    .font(.system(size: 13.5, design: palette.fontDesign))
                    .foregroundStyle(palette.primaryText)
                    .lineSpacing(3.5)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: palette.rowCornerRadius, style: .continuous)
                .fill(message.role == .user ? palette.userBubbleFill : palette.assistantBubbleFill)
        )
    }

    private func localizedMarkdown(_ text: String) -> AttributedString {
        (try? AttributedString(
            markdown: text,
            options: AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        )) ?? AttributedString(text)
    }

    // MARK: - In My Life Vocabulary View

    private var vocabModeView: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Button {
                    viewModel.exitVocabMode()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 11, weight: .semibold))
                        Text("Back")
                            .font(.system(size: 12, weight: .medium, design: palette.fontDesign))
                    }
                    .foregroundStyle(palette.secondaryText)
                }
                .buttonStyle(.plain)

                Spacer()

                Text("In My Life · Vocabulary")
                    .font(.system(size: 11, weight: .medium, design: palette.fontDesign))
                    .foregroundStyle(palette.secondaryText)

                Button {
                    viewModel.openInMyLifeSettingsFromPanel()
                } label: {
                    Image(systemName: "gearshape")
                        .font(.system(size: 12))
                        .foregroundStyle(palette.secondaryText)
                }
                .buttonStyle(.plain)
                .help("In My Life Settings")
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 9)

            themeDivider.opacity(0.6)

            ScrollView(.vertical, showsIndicators: true) {
                VStack(alignment: .leading, spacing: 10) {
                    if viewModel.vocabLoading {
                        HStack(spacing: 8) {
                            ProgressView()
                                .controlSize(.small)
                            Text("Loading from In My Life…")
                                .font(.system(size: 13, design: palette.fontDesign))
                                .foregroundStyle(palette.secondaryText)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, 110)
                    } else if let errorText = viewModel.vocabError {
                        VStack(alignment: .leading, spacing: 8) {
                            Label(errorText, systemImage: "exclamationmark.triangle.fill")
                                .font(.system(size: 12.5, design: palette.fontDesign))
                                .foregroundStyle(palette.errorColor)
                                .textSelection(.enabled)

                            if let retry = viewModel.vocabRetry {
                                Button("Try Again", action: retry)
                                    .buttonStyle(.borderedProminent)
                                    .controlSize(.small)
                            } else {
                                Button("Open In My Life Settings") {
                                    viewModel.openInMyLifeSettingsFromPanel()
                                }
                                .buttonStyle(.borderedProminent)
                                .controlSize(.small)
                            }
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            palette.errorColor.opacity(0.12),
                            in: RoundedRectangle(cornerRadius: palette.rowCornerRadius, style: .continuous)
                        )
                    } else if let status = viewModel.vocabReviewStatus {
                        vocabReviewStatusCard(status)
                    } else if viewModel.vocabWords.isEmpty {
                        VStack(spacing: 8) {
                            Text("No words matched \"\(viewModel.vocabLastQuery)\" in In My Life.")
                                .font(.system(size: 13, design: palette.fontDesign))
                                .foregroundStyle(palette.secondaryText)

                            if !viewModel.vocabLastQuery.isEmpty {
                                Button("Add \"\(viewModel.vocabLastQuery)\" to Learning") {
                                    viewModel.saveWordToInMyLife(word: viewModel.vocabLastQuery, status: .learning)
                                }
                                .buttonStyle(.borderedProminent)
                                .controlSize(.small)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, 95)
                    } else {
                        ForEach(viewModel.vocabWords) { word in
                            vocabWordCard(word)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
        }
        .frame(height: 370)
    }

    private func vocabReviewStatusCard(_ status: VocabReviewStatus) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                vocabStatPill(label: "Due Now", value: "\(status.dueNow)", highlight: status.dueNow > 0)
                vocabStatPill(label: "Learning", value: "\(status.learning)", highlight: false)
                vocabStatPill(label: "Later", value: "\(status.later)", highlight: false)
                vocabStatPill(label: "Known", value: "\(status.known)", highlight: false)
            }

            if !status.dueWords.isEmpty {
                Text("Due for review (click to inspect)")
                    .font(.system(size: 11, weight: .semibold, design: palette.fontDesign))
                    .foregroundStyle(palette.tertiaryText)
                    .textCase(.uppercase)

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: 6)], alignment: .leading, spacing: 6) {
                    ForEach(status.dueWords, id: \.self) { dueWord in
                        Button {
                            viewModel.runVocabLookup(dueWord)
                        } label: {
                            Text(dueWord)
                                .font(.system(size: 12.5, weight: .medium, design: palette.fontDesign))
                                .foregroundStyle(palette.primaryText)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(palette.pillBackground, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
            } else {
                Text("All caught up — no words due right now.")
                    .font(.system(size: 13, design: palette.fontDesign))
                    .foregroundStyle(palette.secondaryText)
            }
        }
    }

    private func vocabStatPill(label: String, value: String, highlight: Bool) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(.system(size: 18, weight: .bold, design: palette.fontDesign))
                .monospacedDigit()
                .foregroundStyle(highlight ? palette.accent : palette.primaryText)
            Text(label)
                .font(.system(size: 10.5, weight: .medium, design: palette.fontDesign))
                .foregroundStyle(palette.secondaryText)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            highlight ? palette.selectionFill : palette.pillBackground,
            in: RoundedRectangle(cornerRadius: palette.rowCornerRadius, style: .continuous)
        )
    }

    private func vocabWordCard(_ word: VocabWord) -> some View {
        let cartoon = CartoonCache.shared.image(for: word.word)

        return HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 7) {
                HStack(alignment: .center, spacing: 8) {
                    Text(word.word)
                        .font(.system(size: 16, weight: .bold, design: palette.fontDesign))
                        .foregroundStyle(palette.primaryText)

                    Text(word.status.displayName)
                        .font(.system(size: 10.5, weight: .semibold, design: palette.fontDesign))
                        .foregroundStyle(vocabStatusColor(word.status))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(vocabStatusColor(word.status).opacity(0.16), in: Capsule())

                    if let rank = word.rank {
                        Text("#\(rank)")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(palette.tertiaryText)
                    }

                    Spacer()

                    if word.percentToKnown > 0 || word.status == .learning || word.status == .known {
                        HStack(spacing: 6) {
                            ZStack(alignment: .leading) {
                                Capsule().fill(palette.pillBackground)
                                Capsule()
                                    .fill(Color.blue)
                                    .frame(width: 58 * CGFloat(min(max(word.percentToKnown, 0), 100)) / 100.0)
                            }
                            .frame(width: 58, height: 5)

                            Text("\(word.percentToKnown)%")
                                .font(.system(size: 11, weight: .semibold, design: palette.fontDesign))
                                .monospacedDigit()
                                .foregroundStyle(palette.secondaryText)
                        }
                    }
                }

                if !word.meaning.isEmpty {
                    Text(word.meaning)
                        .font(.system(size: 13, design: palette.fontDesign))
                        .foregroundStyle(palette.primaryText.opacity(0.94))
                        .textSelection(.enabled)
                }

                if let thai = word.thai, !thai.isEmpty {
                    Text(thai)
                        .font(.system(size: 13, weight: .medium, design: palette.fontDesign))
                        .foregroundStyle(palette.secondaryText)
                        .textSelection(.enabled)
                }

                if let note = word.note, !note.isEmpty {
                    Text("Note: \(note)")
                        .font(.system(size: 12, design: palette.fontDesign))
                        .foregroundStyle(palette.tertiaryText)
                        .textSelection(.enabled)
                }

                HStack(spacing: 6) {
                    vocabActionButton("Learning", active: word.status == .learning) {
                        viewModel.saveWordToInMyLife(word: word.word, status: .learning)
                    }
                    vocabActionButton("Later", active: word.status == .later) {
                        viewModel.saveWordToInMyLife(word: word.word, status: .later)
                    }
                    vocabActionButton("Known", active: word.status == .known) {
                        viewModel.saveWordToInMyLife(word: word.word, status: .known)
                    }
                    Spacer()
                    Button("Copy") {
                        viewModel.copyVocabWord(word)
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .medium, design: palette.fontDesign))
                    .foregroundStyle(palette.secondaryText)
                }
                .padding(.top, 2)
            }

            if let cartoon {
                Image(nsImage: cartoon)
                    .resizable()
                    .aspectRatio(16.0 / 9.0, contentMode: .fill)
                    .frame(width: 152, height: 86)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(palette.borderColor, lineWidth: 1)
                    )
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: palette.rowCornerRadius, style: .continuous)
                .fill(palette.userBubbleFill)
        )
    }

    private func vocabActionButton(_ title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11, weight: .semibold, design: palette.fontDesign))
                .foregroundStyle(active ? palette.primaryText : palette.secondaryText)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(
                    active ? palette.selectionFill : palette.pillBackground,
                    in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .strokeBorder(active ? palette.selectionBorder : Color.clear, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }

    private func vocabStatusColor(_ status: VocabStatus) -> Color {
        switch status {
        case .learning: return .blue
        case .later: return .orange
        case .known: return .green
        case .unmarked: return palette.secondaryText
        }
    }

    // MARK: - Expanded Dictionary View

    private func expandedDictionaryView(_ entry: DictionaryEntry) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Button {
                    viewModel.handleEscape()
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(palette.secondaryText)
                }
                .buttonStyle(.plain)

                Text(entry.word)
                    .font(.system(size: 20, weight: .bold, design: palette.fontDesign))
                    .foregroundStyle(palette.primaryText)

                if let phonetic = entry.phonetic {
                    Text(phonetic)
                        .font(.system(size: 14, design: palette.fontDesign))
                        .foregroundStyle(palette.secondaryText)
                }

                Spacer()

                Button {
                    _ = viewModel.saveSelectedDictionaryToLearning()
                } label: {
                    Label("Add to Learning", systemImage: "plus.circle.fill")
                        .font(.system(size: 11.5, weight: .semibold, design: palette.fontDesign))
                        .foregroundStyle(palette.primaryText)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(palette.pillBackground, in: Capsule())
                }
                .buttonStyle(.plain)
                .help("Save to Learning in In My Life (⌘L)")
            }
            .padding(.horizontal, 18)
            .padding(.top, 14)
            .padding(.bottom, 10)

            ScrollView(.vertical, showsIndicators: true) {
                VStack(alignment: .leading, spacing: 12) {
                    if let cartoon = CartoonCache.shared.image(for: entry.word) {
                        Image(nsImage: cartoon)
                            .resizable()
                            .aspectRatio(16.0 / 9.0, contentMode: .fit)
                            .frame(maxWidth: 260)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .strokeBorder(palette.borderColor, lineWidth: 1)
                            )
                    }

                    Text(entry.fullDefinition)
                        .font(.system(size: 13.5, design: palette.fontDesign))
                        .foregroundStyle(palette.primaryText.opacity(0.94))
                        .lineSpacing(4)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 14)
            }
        }
        .frame(height: 340)
    }

    // MARK: - Footer

    private func agentUsageSummaryItem(_ item: AgentUsageSummaryItem) -> some View {
        HStack(spacing: 5) {
            if let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: item.provider.appBundleIdentifier) {
                Image(nsImage: IconCache.shared.icon(for: app.path))
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 16, height: 16)
            } else {
                Text(item.provider.displayName)
            }
            Text(item.percentText)
                .monospacedDigit()
        }
        .font(.system(size: 11, weight: .medium, design: palette.fontDesign))
        .foregroundStyle(palette.secondaryText)
        .help("\(item.provider.displayName) 5-hour usage. Type /usage for all limits")
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(item.provider.displayName) 5-hour usage \(item.percentText)")
    }

    private var footerBar: some View {
        HStack(spacing: 14) {
            Text("WhereIsPP")
                .font(.system(size: 11, weight: .medium, design: palette.fontDesign))
                .foregroundStyle(palette.tertiaryText)

            ForEach(viewModel.agentUsageSummary) { item in
                agentUsageSummaryItem(item)
            }

            Spacer()

            if viewModel.isInAIMode {
                keyHint("⏎", "Send")
                keyHint("⌘C", "Copy")
                keyHint("⌘K", "Clear")
                keyHint("Esc", viewModel.isStreamingAI ? "Stop" : "Back")
            } else if viewModel.isInVocabMode {
                keyHint("⏎", "Search")
                keyHint("⌘C", "Copy")
                keyHint("Esc", "Back")
            } else if viewModel.clipTab == .screenshots {
                if !viewModel.screenshotItems.isEmpty {
                    keyHint("⏎", "Copy")
                    keyHint("⌘⏎", "Show in Finder")
                }
                keyHint("Tab", "Clipboard")
                keyHint("Esc", "Back")
            } else if viewModel.isInClipMode {
                if viewModel.needsClipboardConsent {
                    keyHint("⏎", "Turn on")
                } else if !viewModel.clipItems.isEmpty {
                    keyHint("⏎", "Copy")
                    keyHint("⌘D", "Delete")
                }
                keyHint("Tab", "Screenshots")
                keyHint("Esc", "Back")
            } else if viewModel.expandedDictionary != nil {
                keyHint("⌘L", "Learn")
                keyHint("⏎", "Copy")
                keyHint("⌘⏎", "Dictionary.app")
                keyHint("Esc", "Back")
            } else if let selected = viewModel.selectedResult {
                switch selected {
                case .command(let action):
                    keyHint("⏎", action.argument.isEmpty && action.isAutocompleteOnly ? "Complete" : "Run")
                    keyHint("Esc", "Close")
                case .themeOption:
                    keyHint("⏎", "Apply Theme")
                    keyHint("Esc", "Close")
                case .agentUsage(let limit):
                    keyHint("⏎", limit.limitName == nil ? "Open App" : "Copy")
                    keyHint("Esc", "Close")
                case .recentSearch:
                    keyHint("⏎", "Run")
                    keyHint("Esc", "Close")
                case .calculator:
                    keyHint("⏎", "Copy")
                    keyHint("Esc", "Close")
                case .app:
                    keyHint("⏎", "Open")
                    keyHint("⌘⏎", "Reveal")
                    keyHint("Esc", "Close")
                case .setting:
                    keyHint("⏎", "Open Settings")
                    keyHint("Esc", "Close")
                case .file:
                    keyHint("⏎", "Open")
                    keyHint("⌘⏎", "Reveal")
                    keyHint("Esc", "Close")
                case .screenshot:
                    keyHint("⏎", "Copy")
                    keyHint("⌘⏎", "Show in Finder")
                    keyHint("Esc", "Close")
                case .dictionary:
                    keyHint("⏎", "Expand")
                    keyHint("⌘L", "Learn")
                    keyHint("⌘C", "Copy")
                    keyHint("⌘⏎", "Dictionary.app")
                }
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 34)
        .background(palette.footerBackground)
    }

    private func keyHint(_ keys: String, _ label: String) -> some View {
        HStack(spacing: 4) {
            Text(keys)
                .font(.system(size: 10, weight: .semibold, design: palette.theme == .retroTerminal ? .monospaced : .rounded))
                .foregroundStyle(palette.secondaryText)
                .padding(.horizontal, 5)
                .padding(.vertical, 2)
                .background(
                    palette.pillBackground,
                    in: RoundedRectangle(cornerRadius: 4, style: .continuous)
                )
            Text(label)
                .font(.system(size: 11, design: palette.fontDesign))
                .foregroundStyle(palette.secondaryText)
        }
    }

    private func selectionBackground(isSelected: Bool) -> some View {
        RoundedRectangle(cornerRadius: palette.rowCornerRadius, style: .continuous)
            .fill(isSelected ? palette.selectionFill : Color.clear)
            .overlay(
                RoundedRectangle(cornerRadius: palette.rowCornerRadius, style: .continuous)
                    .strokeBorder(isSelected ? palette.selectionBorder : Color.clear, lineWidth: 1)
            )
    }
}

struct BlueprintGridView: View {
    var body: some View {
        Canvas { context, size in
            let step: CGFloat = 18
            var path = Path()
            var x: CGFloat = step
            while x < size.width {
                path.move(to: CGPoint(x: x, y: 0))
                path.addLine(to: CGPoint(x: x, y: size.height))
                x += step
            }
            var y: CGFloat = step
            while y < size.height {
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: size.width, y: y))
                y += step
            }
            context.stroke(path, with: .color(Color(red: 0.35, green: 0.55, blue: 1.0, opacity: 0.09)), lineWidth: 0.6)
        }
        .allowsHitTesting(false)
    }
}
