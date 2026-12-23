import AppKit
import SwiftUI
import WhereIsPPCore

struct LauncherTextField: NSViewRepresentable {
    @Binding var text: String
    let placeholder: String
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
        field.font = NSFont.systemFont(ofSize: 20, weight: .regular)
        field.textColor = .labelColor
        field.placeholderString = placeholder
        field.lineBreakMode = .byTruncatingTail
        field.usesSingleLineMode = true
        field.cell?.sendsActionOnEndEditing = false
        field.delegate = context.coordinator
        return field
    }

    func updateNSView(_ nsView: NSTextField, context: Context) {
        if nsView.placeholderString != placeholder {
            nsView.placeholderString = placeholder
        }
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
                if let editor = nsView.currentEditor() {
                    editor.selectedRange = NSRange(location: nsView.stringValue.utf16.count, length: 0)
                }
            }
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

    var body: some View {
        VStack(spacing: 0) {
            searchBar

            if viewModel.isInAIMode {
                Divider().opacity(0.4)
                aiChatView
                Divider().opacity(0.4)
                footerBar
            } else if let expanded = viewModel.expandedDictionary {
                Divider().opacity(0.4)
                expandedDictionaryView(expanded)
                Divider().opacity(0.4)
                footerBar
            } else if !viewModel.results.isEmpty {
                Divider().opacity(0.4)
                resultsList
                Divider().opacity(0.4)
                footerBar
            }
        }
        .frame(width: LauncherPanel.panelWidth)
        .background(
            VisualEffectView(material: .hudWindow, blendingMode: .behindWindow, state: .active)
        )
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.14), lineWidth: 1)
        )
    }

    // MARK: - Search / Prompt Bar

    private var searchBar: some View {
        HStack(spacing: 12) {
            if viewModel.isInAIMode {
                Image(systemName: "sparkles")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(Color.accentColor)
            } else {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(.secondary)
            }

            LauncherTextField(
                text: $viewModel.query,
                placeholder: viewModel.isInAIMode
                    ? (viewModel.aiMessages.isEmpty
                        ? "Ask \(viewModel.activeAIProviderName) anything…"
                        : "Ask a follow-up…")
                    : "Search apps, calculate, define, or /ai…",
                focusTrigger: focusTrigger
            )
            .frame(height: 28)

            if let toast = viewModel.toastMessage {
                Text(toast)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.accentColor.opacity(0.22), in: Capsule())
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
                            .font(.system(size: 11, weight: .medium))
                    }
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.primary.opacity(0.08), in: Capsule())
                }
                .buttonStyle(.plain)
            } else if !viewModel.query.isEmpty {
                Button {
                    viewModel.query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 15))
                        .foregroundStyle(.secondary)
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
                            sectionHeader(for: item)
                        }

                        rowView(for: item, index: index, isSelected: index == viewModel.selectedIndex)
                            .id(item.id)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                viewModel.selectedIndex = index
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
        let current = viewModel.results[index]
        switch current {
        case .command:
            if index == 0 { return true }
            if case .command = viewModel.results[index - 1] { return false }
            return true
        case .calculator:
            return false
        case .app:
            if index == 0 { return true }
            if case .app = viewModel.results[index - 1] { return false }
            return true
        case .dictionary:
            if index == 0 { return true }
            if case .dictionary = viewModel.results[index - 1] { return false }
            return true
        }
    }

    private func sectionHeader(for item: SearchResult) -> some View {
        let title: String = {
            switch item {
            case .command: return "Commands"
            case .calculator: return "Calculator"
            case .app: return viewModel.isShowingRecentApps ? "Recent" : "Applications"
            case .dictionary: return "Dictionary"
            }
        }()

        return Text(title)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.secondary)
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
        case .calculator(let math):
            calculatorRow(math, isSelected: isSelected)
        case .app(let app, _):
            appRow(app, index: index, isSelected: isSelected)
        case .dictionary(let entry):
            dictionaryRow(entry, isSelected: isSelected)
        }
    }

    private func commandRow(_ action: SlashCommandAction, isSelected: Bool) -> some View {
        HStack(spacing: 12) {
            Image(systemName: action.definition.symbolName)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
                .frame(width: 28, height: 28)
                .background(
                    Color.primary.opacity(0.07),
                    in: RoundedRectangle(cornerRadius: 7, style: .continuous)
                )

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(action.definition.trigger)
                        .font(.system(size: 14, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.primary)

                    if action.definition.kind == .ai || action.definition.kind == .chat {
                        Text(viewModel.activeAIProviderName)
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.primary.opacity(0.08), in: Capsule())
                    }
                }

                Text(commandSubtitle(for: action))
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            Text(commandBadge(for: action))
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(selectionBackground(isSelected: isSelected))
    }

    private func commandSubtitle(for action: SlashCommandAction) -> String {
        if !action.argument.isEmpty {
            return "Ask \(viewModel.activeAIProviderName): \"\(action.argument)\""
        }
        return action.definition.subtitle
    }

    private func commandBadge(for action: SlashCommandAction) -> String {
        if !action.argument.isEmpty {
            return "⏎ Send"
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
                .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)

            VStack(alignment: .leading, spacing: 2) {
                Text(math.expression)
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Text("Calculator")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.tertiary)
            }

            Spacer(minLength: 12)

            Text(math.formattedValue)
                .font(.system(size: 24, weight: .semibold, design: .rounded))
                .foregroundStyle(.primary)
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
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                if let parentHint = appParentHint(for: app.path) {
                    Text(parentHint)
                        .font(.system(size: 11))
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 8)

            if index < 9 {
                Text("⌘\(index + 1)")
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(.secondary.opacity(isSelected ? 0.9 : 0.55))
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

    private func dictionaryRow(_ entry: DictionaryEntry, isSelected: Bool) -> some View {
        HStack(alignment: .top, spacing: 11) {
            Image(systemName: "book.closed.fill")
                .font(.system(size: 18))
                .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
                .frame(width: 28, height: 28)
                .padding(.top, 1)

            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(entry.word)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.primary)

                    if let phonetic = entry.phonetic {
                        Text(phonetic)
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                }

                Text(entry.summary)
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 6)

            Image(systemName: "chevron.right")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.tertiary)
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
                            .font(.system(size: 12, weight: .medium))
                    }
                    .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)

                Spacer()

                Text("\(viewModel.activeAIProviderName) · \(viewModel.aiSettings.model(for: viewModel.aiSettings.selectedProvider))")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)

                Button {
                    viewModel.openAISettingsFromPanel()
                } label: {
                    Image(systemName: "gearshape")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help("AI Settings")
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 9)

            Divider().opacity(0.25)

            ScrollViewReader { proxy in
                ScrollView(.vertical, showsIndicators: true) {
                    VStack(alignment: .leading, spacing: 12) {
                        if viewModel.aiMessages.isEmpty && viewModel.aiError == nil {
                            VStack(spacing: 6) {
                                Image(systemName: "sparkles")
                                    .font(.system(size: 24))
                                    .foregroundStyle(.secondary)
                                Text("Type a message above and press ⏎")
                                    .font(.system(size: 13))
                                    .foregroundStyle(.secondary)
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
                                    .font(.system(size: 12.5))
                                    .foregroundStyle(.red)
                                    .textSelection(.enabled)

                                Button("Open AI Settings") {
                                    viewModel.openAISettingsFromPanel()
                                }
                                .buttonStyle(.borderedProminent)
                                .controlSize(.small)
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                Color.red.opacity(0.1),
                                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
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
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(message.role == .user ? Color.secondary : Color.accentColor)
                .textCase(.uppercase)

            if message.content.isEmpty && viewModel.isStreamingAI {
                HStack(spacing: 6) {
                    ProgressView()
                        .controlSize(.small)
                        .scaleEffect(0.7)
                    Text("Thinking…")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                }
            } else {
                Text(localizedMarkdown(message.content))
                    .font(.system(size: 13.5))
                    .foregroundStyle(.primary.opacity(0.95))
                    .lineSpacing(3.5)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(message.role == .user ? Color.primary.opacity(0.06) : Color.accentColor.opacity(0.09))
        )
    }

    private func localizedMarkdown(_ text: String) -> AttributedString {
        (try? AttributedString(
            markdown: text,
            options: AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        )) ?? AttributedString(text)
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
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)

                Text(entry.word)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(.primary)

                if let phonetic = entry.phonetic {
                    Text(phonetic)
                        .font(.system(size: 14))
                        .foregroundStyle(.secondary)
                }

                Spacer()
            }
            .padding(.horizontal, 18)
            .padding(.top, 14)
            .padding(.bottom, 10)

            ScrollView(.vertical, showsIndicators: true) {
                Text(entry.fullDefinition)
                    .font(.system(size: 13.5))
                    .foregroundStyle(.primary.opacity(0.92))
                    .lineSpacing(4)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 18)
                    .padding(.bottom, 14)
            }
        }
        .frame(height: 340)
    }

    // MARK: - Footer

    private var footerBar: some View {
        HStack(spacing: 14) {
            Text("WhereIsPP")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.tertiary)

            Spacer()

            if viewModel.isInAIMode {
                keyHint("⏎", "Send")
                keyHint("⌘C", "Copy")
                keyHint("⌘K", "Clear")
                keyHint("Esc", viewModel.isStreamingAI ? "Stop" : "Back")
            } else if viewModel.expandedDictionary != nil {
                keyHint("⏎", "Copy")
                keyHint("⌘⏎", "Dictionary.app")
                keyHint("Esc", "Back")
            } else if let selected = viewModel.selectedResult {
                switch selected {
                case .command(let action):
                    keyHint("⏎", action.argument.isEmpty && action.isAutocompleteOnly ? "Complete" : "Run")
                    keyHint("Esc", "Close")
                case .calculator:
                    keyHint("⏎", "Copy")
                    keyHint("Esc", "Close")
                case .app:
                    keyHint("⏎", "Open")
                    keyHint("⌘⏎", "Reveal")
                    keyHint("Esc", "Close")
                case .dictionary:
                    keyHint("⏎", "Expand")
                    keyHint("⌘C", "Copy")
                    keyHint("⌘⏎", "Dictionary.app")
                }
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 34)
        .background(Color.primary.opacity(0.03))
    }

    private func keyHint(_ keys: String, _ label: String) -> some View {
        HStack(spacing: 4) {
            Text(keys)
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 5)
                .padding(.vertical, 2)
                .background(Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
            Text(label)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
        }
    }

    private func selectionBackground(isSelected: Bool) -> some View {
        RoundedRectangle(cornerRadius: 9, style: .continuous)
            .fill(isSelected ? Color.accentColor.opacity(0.22) : Color.clear)
    }
}
