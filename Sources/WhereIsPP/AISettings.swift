import Foundation
import Observation
import WhereIsPPCore

@MainActor
@Observable
final class AISettings {
    private static let providerKey = "com.personal.whereispp.ai.provider.v1"
    private static let modelPrefixKey = "com.personal.whereispp.ai.model.v1."

    var selectedProvider: AIProvider {
        didSet {
            UserDefaults.standard.set(selectedProvider.rawValue, forKey: Self.providerKey)
        }
    }

    var models: [AIProvider: String] = [:]
    private var savedKeys: [AIProvider: Bool] = [:]
    @ObservationIgnored private let vault: SecretVault

    init(vault: SecretVault = .app) {
        self.vault = vault
        let saved = UserDefaults.standard.string(forKey: Self.providerKey)
        self.selectedProvider = saved.flatMap(AIProvider.init(rawValue:)) ?? .gemini

        var loadedModels: [AIProvider: String] = [:]
        for provider in AIProvider.allCases {
            let stored = UserDefaults.standard.string(forKey: Self.modelPrefixKey + provider.rawValue)
            loadedModels[provider] = (stored?.isEmpty == false) ? stored! : provider.defaultModel
        }
        self.models = loadedModels
        Task { await refreshSavedKeys() }
    }

    func model(for provider: AIProvider) -> String {
        let value = models[provider]?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return value.isEmpty ? provider.defaultModel : value
    }

    func setModel(_ model: String, for provider: AIProvider) {
        let trimmed = model.trimmingCharacters(in: .whitespacesAndNewlines)
        let effective = trimmed.isEmpty ? provider.defaultModel : trimmed
        models[provider] = effective
        UserDefaults.standard.set(effective, forKey: Self.modelPrefixKey + provider.rawValue)
    }

    func resetModel(for provider: AIProvider) {
        setModel(provider.defaultModel, for: provider)
    }

    /// Whether a key is saved. nil until the keychain has answered.
    func hasAPIKey(for provider: AIProvider) -> Bool? {
        savedKeys[provider]
    }

    /// Looks only whether keys exist, so macOS does not ask the user for anything.
    func refreshSavedKeys() async {
        for provider in AIProvider.allCases {
            savedKeys[provider] = try? await vault.exists(Self.secretID(provider))
        }
    }

    /// Reads the key. macOS may ask the user for permission here.
    func apiKey(for provider: AIProvider) async throws -> String? {
        let data = try await vault.read(Self.secretID(provider))
        return data.flatMap { String(data: $0, encoding: .utf8) }.flatMap { $0.isEmpty ? nil : $0 }
    }

    func allowAskingAgain(for provider: AIProvider) {
        vault.allowAskingAgain(Self.secretID(provider))
    }

    func saveAPIKey(_ key: String, for provider: AIProvider) async throws {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        try await vault.write(Data(trimmed.utf8), for: Self.secretID(provider))
        savedKeys[provider] = true
    }

    func deleteAPIKey(for provider: AIProvider) async throws {
        try await vault.delete(Self.secretID(provider))
        savedKeys[provider] = false
    }

    private static func secretID(_ provider: AIProvider) -> SecretID {
        SecretID(service: "com.personal.whereispp.apikeys", account: provider.rawValue)
    }
}
