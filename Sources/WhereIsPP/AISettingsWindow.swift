import AppKit
import SwiftUI
import WhereIsPPCore

@MainActor
final class AISettingsWindowController {
    private var window: NSWindow?
    private let settings: AISettings

    init(settings: AISettings) {
        self.settings = settings
    }

    func show() {
        if let existing = window {
            NSApplication.shared.activate(ignoringOtherApps: true)
            existing.makeKeyAndOrderFront(nil)
            return
        }

        let rootView = AISettingsView(settings: settings) { [weak self] in
            self?.window?.close()
        }
        let hosting = NSHostingController(rootView: rootView)

        let win = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 460, height: 340),
            styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        win.title = "WhereIsPP — AI Settings"
        win.isReleasedWhenClosed = false
        win.contentViewController = hosting
        win.center()

        window = win
        NSApplication.shared.activate(ignoringOtherApps: true)
        win.makeKeyAndOrderFront(nil)
    }
}

private struct AISettingsView: View {
    @Bindable var settings: AISettings
    let onDone: () -> Void

    @State private var modelText: String = ""
    @State private var apiKeyInput: String = ""
    @State private var statusMessage: String?
    @State private var isErrorStatus: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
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
                        settings.hasAPIKey(for: settings.selectedProvider) ? "Saved in Keychain" : "Not set",
                        systemImage: settings.hasAPIKey(for: settings.selectedProvider)
                            ? "checkmark.shield.fill"
                            : "exclamationmark.triangle.fill"
                    )
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(settings.hasAPIKey(for: settings.selectedProvider) ? Color.green : Color.orange)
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

                    if settings.hasAPIKey(for: settings.selectedProvider) {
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

            Spacer()

            HStack {
                Text("Use `/ai <prompt>` or `/chat` in WhereIsPP.")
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
        .frame(width: 460, height: 340)
        .onAppear {
            syncFields()
        }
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
        do {
            try settings.saveAPIKey(apiKeyInput, for: settings.selectedProvider)
            apiKeyInput = ""
            showStatus("Saved \(settings.selectedProvider.displayName) API key to Keychain.", isError: false)
        } catch {
            showStatus("Keychain error: \(error.localizedDescription)", isError: true)
        }
    }

    private func removeKey() {
        do {
            try settings.deleteAPIKey(for: settings.selectedProvider)
            showStatus("Removed \(settings.selectedProvider.displayName) API key.", isError: false)
        } catch {
            showStatus("Keychain error: \(error.localizedDescription)", isError: true)
        }
    }

    private func showStatus(_ msg: String, isError: Bool) {
        statusMessage = msg
        isErrorStatus = isError
    }
}
