import Foundation

/// Names one saved secret, such as an API key.
public struct SecretID: Hashable, Sendable {
    public let service: String
    public let account: String

    public init(service: String, account: String) {
        self.service = service
        self.account = account
    }
}

public enum SecretError: LocalizedError, Equatable, Sendable {
    /// macOS wants to ask the user first, or the user said no.
    case notAllowed
    case failed(String)

    public var errorDescription: String? {
        switch self {
        case .notAllowed:
            return "WhereIsPP has no access to its saved login or key in your keychain. Nothing was deleted."
        case .failed(let message):
            return "Keychain error: \(message)"
        }
    }
}

/// The real keychain, or a fake one in tests. Calls may block for as long as macOS shows a question.
/// With `mayAsk` false, a call that needs the user must fail with `SecretError.notAllowed` instead.
public protocol SecretBackend: Sendable {
    /// Must not need permission, so it never makes macOS ask.
    func exists(_ id: SecretID) throws -> Bool
    func read(_ id: SecretID, mayAsk: Bool) throws -> Data?
    func write(_ data: Data, for id: SecretID, mayAsk: Bool) throws
    func delete(_ id: SecretID, mayAsk: Bool) throws
}

/// The only way the app reaches the keychain.
///
/// Keychain calls stop the thread they run on while macOS asks the user, so they run one at a time on
/// their own queue and the app stays responsive. Each call is first tried silently. Only if macOS needs
/// the user, `willAsk` lets the launcher get out of the way and the call is made again.
/// After a "no" it does not ask again until `allowAskingAgain`.
@MainActor
public final class SecretVault {
    public var willAsk: (() -> Void)?
    public var didAsk: (() -> Void)?

    private let backend: any SecretBackend
    private let queue = DispatchQueue(label: "com.personal.whereispp.keychain", qos: .userInitiated)
    /// Kept in memory, so an "Allow" that is valid once is enough until the app quits.
    private var known: [SecretID: Data] = [:]
    private var refused: Set<SecretID> = []
    private var reads: [SecretID: Task<Data?, Error>] = [:]
    private var changes: [SecretID: Int] = [:]

    public init(backend: any SecretBackend) {
        self.backend = backend
    }

    public func exists(_ id: SecretID) async throws -> Bool {
        if known[id] != nil { return true }
        return try await run { try $0.exists(id) }
    }

    /// Returns nil if nothing is saved. Calls made at the same time share one read.
    public func read(_ id: SecretID) async throws -> Data? {
        if let data = known[id] { return data }
        if let running = reads[id] { return try await running.value }

        let change = changes[id, default: 0]
        let task = Task { () throws -> Data? in
            defer { reads[id] = nil }
            let data = try await askingIfNeeded(id, isUserAction: false) { try $0.read(id, mayAsk: $1) }
            // Something newer may have been saved or deleted while macOS was asking.
            guard changes[id, default: 0] == change else { return known[id] }
            known[id] = data
            return data
        }
        reads[id] = task
        return try await task.value
    }

    /// With `keepIfFailed`, the new value is used until the app quits even if it could not be saved.
    public func write(_ data: Data, for id: SecretID, keepIfFailed: Bool = false) async throws {
        changes[id, default: 0] += 1
        let change = changes[id]
        if keepIfFailed { known[id] = data }
        try await askingIfNeeded(id, isUserAction: !keepIfFailed) { try $0.write(data, for: id, mayAsk: $1) }
        if changes[id] == change { known[id] = data }
    }

    public func delete(_ id: SecretID) async throws {
        try await askingIfNeeded(id, isUserAction: true) { try $0.delete(id, mayAsk: $1) }
        changes[id, default: 0] += 1
        known[id] = nil
    }

    /// Call this only when the user chooses to try again.
    public func allowAskingAgain(_ id: SecretID) {
        refused.remove(id)
    }

    private func askingIfNeeded<T: Sendable>(
        _ id: SecretID,
        isUserAction: Bool,
        _ body: @escaping @Sendable (any SecretBackend, _ mayAsk: Bool) throws -> T
    ) async throws -> T {
        do {
            return try await run { try body($0, false) }
        } catch SecretError.notAllowed {
            guard isUserAction || !refused.contains(id) else { throw SecretError.notAllowed }
        }

        willAsk?()
        defer { didAsk?() }
        do {
            let value = try await run { try body($0, true) }
            refused.remove(id)
            return value
        } catch SecretError.notAllowed {
            refused.insert(id)
            throw SecretError.notAllowed
        }
    }

    private func run<T: Sendable>(_ body: @escaping @Sendable (any SecretBackend) throws -> T) async throws -> T {
        let backend = self.backend
        return try await withCheckedThrowingContinuation { continuation in
            queue.async { continuation.resume(with: Swift.Result { try body(backend) }) }
        }
    }
}
