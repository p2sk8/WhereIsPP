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
        if nsView.stringValue != text {
            nsView.stringValue = text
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
            // Suppress system beep for keys handled by our local event monitor
            if commandSelector == #selector(NSResponder.moveUp(_:))
                || commandSelector == #selector(NSResponder.moveDown(_:))
                || commandSelector == #selector(NSResponder.insertNewline(_:))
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

            if let expanded = viewModel.expandedDictionary {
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

    // MARK: - Search Bar

    private var searchBar: some View {
        HStack(spacing: 12) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(.secondary)

            LauncherTextField(
                text: $viewModel.query,
                placeholder: "Search apps, calculate, or define…",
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
        case .calculator(let math):
            calculatorRow(math, isSelected: isSelected)
        case .app(let app, _):
            appRow(app, index: index, isSelected: isSelected)
        case .dictionary(let entry):
            dictionaryRow(entry, isSelected: isSelected)
        }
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
        if path.hasPrefix("/System/Applications/Utilities/") {
            return "Utilities"
        }
        if path.hasPrefix("/Applications/Utilities/") {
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

            if viewModel.expandedDictionary != nil {
                keyHint("⏎", "Copy")
                keyHint("⌘⏎", "Dictionary.app")
                keyHint("Esc", "Back")
            } else if let selected = viewModel.selectedResult {
                switch selected {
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
