import AppKit
import SwiftUI
import WhereIsPPCore

enum SettingsTab: String, CaseIterable, Identifiable {
    case ai
    case inMyLife

    var id: String { rawValue }
    var title: String {
        switch self {
        case .ai: return "AI"
        case .inMyLife: return "In My Life"
        }
    }
}

@MainActor
final class AISettingsWindowController {
    private var window: NSWindow?
    private let settings: AISettings
    private let inMyLifeStore: InMyLifeStore
    private var selectedTab: SettingsTab = .ai

    init(settings: AISettings, inMyLifeStore: InMyLifeStore) {
        self.settings = settings
        self.inMyLifeStore = inMyLifeStore
    }

    func show(tab: SettingsTab = .ai) {
        selectedTab = tab

        if let existing = window {
            existing.contentViewController = NSHostingController(rootView: makeRootView(initialTab: tab))
            NSApplication.shared.activate(ignoringOtherApps: true)
            existing.makeKeyAndOrderFront(nil)
            return
        }

        let hosting = NSHostingController(rootView: makeRootView(initialTab: tab))

        let win = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 470, height: 375),
            styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        win.title = "WhereIsPP — Settings"
        win.isReleasedWhenClosed = false
        win.contentViewController = hosting
        win.center()

        window = win
        NSApplication.shared.activate(ignoringOtherApps: true)
        win.makeKeyAndOrderFront(nil)
    }

    private func makeRootView(initialTab: SettingsTab) -> SettingsWindowView {
        SettingsWindowView(
            settings: settings,
            inMyLifeStore: inMyLifeStore,
            initialTab: initialTab
        ) { [weak self] in
            self?.inMyLifeStore.cancelConnect()
            self?.window?.close()
        }
    }
}

private struct SettingsWindowView: View {
    @Bindable var settings: AISettings
    @Bindable var inMyLifeStore: InMyLifeStore
    let onDone: () -> Void

    @State private var activeTab: SettingsTab

    init(
        settings: AISettings,
        inMyLifeStore: InMyLifeStore,
        initialTab: SettingsTab,
        onDone: @escaping () -> Void
    ) {
        self.settings = settings
        self.inMyLifeStore = inMyLifeStore
        self.onDone = onDone
        self._activeTab = State(initialValue: initialTab)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Picker("Section", selection: $activeTab) {
                ForEach(SettingsTab.allCases) { tab in
                    Text(tab.title).tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            if activeTab == .ai {
                AISettingsTabView(settings: settings)
            } else {
                InMyLifeSettingsTabView(store: inMyLifeStore)
            }

            Spacer(minLength: 0)

            HStack {
                Text(activeTab == .ai
                     ? "Use `/ai <prompt>` or `/chat` in WhereIsPP."
                     : "Use `/vocab [word]`, `/learn <word>`, or `⌘L` on Dictionary.")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Done") {
                    onDone()
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 470, height: 375)
    }
}

private struct AISettingsTabView: View {
    @Bindable var settings: AISettings

    @State private var modelText: String = ""
    @State private var apiKeyInput: String = ""
    private var hasKey: Bool? { settings.hasAPIKey(for: settings.selectedProvider) }
    @State private var statusMessage: String?
    @State private var isErrorStatus: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text("AI Provider")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)

                Picker("Provider", selection: $settings.selectedProvider) {
                    ForEach(AIProvider.allCases) { provider in
                        Text(provider.displayName).tag(provider)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Model")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Reset Default") {
                        settings.resetModel(for: settings.selectedProvider)
                        modelText = settings.model(for: settings.selectedProvider)
                        showStatus("Reset to \(modelText)", isError: false)
                    }
                    .buttonStyle(.link)
                    .font(.system(size: 11))
                }

                TextField(settings.selectedProvider.defaultModel, text: $modelText)
                    .textFieldStyle(.roundedBorder)
                    .onChange(of: modelText) { _, newValue in
                        settings.setModel(newValue, for: settings.selectedProvider)
                    }
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("\(settings.selectedProvider.displayName) API Key")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Label(
                        hasKey == nil ? "Checking…" : hasKey == true ? "Saved in Keychain" : "Not set",
                        systemImage: hasKey == nil
                            ? "circle.dashed"
                            : hasKey == true
                            ? "checkmark.shield.fill"
                            : "exclamationmark.triangle.fill"
                    )
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(hasKey == nil ? Color.secondary : hasKey == true ? Color.green : Color.orange)
                }

                HStack(spacing: 8) {
                    SecureField(settings.selectedProvider.apiKeyPlaceholder, text: $apiKeyInput)
                        .textFieldStyle(.roundedBorder)

                    Button("Paste") {
                        if let clip = NSPasteboard.general.string(forType: .string) {
                            apiKeyInput = clip.trimmingCharacters(in: .whitespacesAndNewlines)
                        }
                    }

                    Button("Save Key") {
                        saveKey()
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(apiKeyInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }

                HStack {
                    Text("Stored securely in your macOS Keychain. Never written to disk.")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)

                    Spacer()

                    if hasKey == true {
                        Button("Remove Key", role: .destructive) {
                            removeKey()
                        }
                        .buttonStyle(.borderless)
                        .font(.system(size: 11))
                        .foregroundStyle(.red)
                    }
                }
            }

            if let statusMessage {
                Text(statusMessage)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(isErrorStatus ? Color.red : Color.secondary)
            }
        }
        .onAppear {
            syncFields()
        }
        .task { await settings.refreshSavedKeys() }
        .onChange(of: settings.selectedProvider) { _, _ in
            syncFields()
            statusMessage = nil
        }
    }

    private func syncFields() {
        modelText = settings.model(for: settings.selectedProvider)
        apiKeyInput = ""
    }

    private func saveKey() {
        let provider = settings.selectedProvider
        let key = apiKeyInput
        Task {
            do {
                try await settings.saveAPIKey(key, for: provider)
                if apiKeyInput == key { apiKeyInput = "" }
                showStatus("Saved \(provider.displayName) API key to Keychain.", isError: false)
            } catch {
                showStatus(error.localizedDescription, isError: true)
            }
        }
    }

    private func removeKey() {
        let provider = settings.selectedProvider
        Task {
            do {
                try await settings.deleteAPIKey(for: provider)
                showStatus("Removed \(provider.displayName) API key.", isError: false)
            } catch {
                showStatus(error.localizedDescription, isError: true)
            }
        }
    }

    private func showStatus(_ msg: String, isError: Bool) {
        statusMessage = msg
        isErrorStatus = isError
    }
}

private struct InMyLifeSettingsTabView: View {
    @Bindable var store: InMyLifeStore

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("In My Life URL")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Label(
                        store.isConnected == nil ? "Checking…" : store.isConnected == true ? "Connected" : "Not connected",
                        systemImage: store.isConnected == true
                            ? "checkmark.shield.fill"
                            : "circle.dashed"
                    )
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(store.isConnected == true ? Color.green : Color.secondary)
                }

                HStack(spacing: 8) {
                    TextField("https://your-in-my-life-app.workers.dev", text: $store.baseURLString)
                        .textFieldStyle(.roundedBorder)

                    Button("Paste") {
                        if let clip = NSPasteboard.general.string(forType: .string) {
                            store.baseURLString = clip.trimmingCharacters(in: .whitespacesAndNewlines)
                        }
                    }
                }

                Text("Signs in via your In My Life `/mcp` OAuth flow (tokens stored in Keychain). WhereIsPP can read and mark vocabulary, never delete.")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 10) {
                if store.isConnecting {
                    ProgressView()
                        .controlSize(.small)
                    Button("Cancel") {
                        store.cancelConnect()
                    }
                } else {
                    Button(store.isConnected == true ? "Reconnect In My Life" : "Connect In My Life") {
                        store.startConnect()
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(store.baseURLString.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                    if store.isConnected == true {
                        Button("Disconnect", role: .destructive) {
                            store.disconnect()
                        }
                    }
                }
            }

            if let host = store.connectedEndpointHost, store.isConnected == true {
                Text("Connected host: \(host)")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }

            if let msg = store.statusMessage {
                Text(msg)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(store.isErrorStatus ? Color.red : Color.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
