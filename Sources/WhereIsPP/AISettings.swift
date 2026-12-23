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
    private(set) var keyVersion: Int = 0

    init() {
        let saved = UserDefaults.standard.string(forKey: Self.providerKey)
        self.selectedProvider = saved.flatMap(AIProvider.init(rawValue:)) ?? .gemini

        var loadedModels: [AIProvider: String] = [:]
        for provider in AIProvider.allCases {
            let stored = UserDefaults.standard.string(forKey: Self.modelPrefixKey + provider.rawValue)
            loadedModels[provider] = (stored?.isEmpty == false) ? stored! : provider.defaultModel
        }
        self.models = loadedModels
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

    func apiKey(for provider: AIProvider) -> String? {
        _ = keyVersion
        return KeychainStore.load(for: provider)
    }

    func hasAPIKey(for provider: AIProvider) -> Bool {
        _ = keyVersion
        return KeychainStore.hasKey(for: provider)
    }

    func saveAPIKey(_ key: String, for provider: AIProvider) throws {
        try KeychainStore.save(apiKey: key, for: provider)
        keyVersion += 1
    }

    func deleteAPIKey(for provider: AIProvider) throws {
        try KeychainStore.delete(for: provider)
        keyVersion += 1
    }
}
