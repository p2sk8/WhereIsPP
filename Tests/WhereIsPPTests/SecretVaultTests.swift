import Foundation
import Testing
@testable import WhereIsPPCore

/// A made-up keychain. While `needsPermission` is true it behaves as macOS does for a new build of the app.
private final class FakeKeychain: SecretBackend, @unchecked Sendable {
    private let lock = NSLock()
    private var items: [SecretID: Data]
    private var needsPermission: Bool
    private var userSaysYes: Bool
    private var questions = 0
    private var running = 0
    private var mostAtOnce = 0
    private var usedMainThread = false
    /// Holds the "dialog" open until the test answers it.
    let dialog = DispatchSemaphore(value: 0)

    init(_ items: [SecretID: Data], needsPermission: Bool = false, userSaysYes: Bool = true) {
        self.items = items
        self.needsPermission = needsPermission
        self.userSaysYes = userSaysYes
    }

    var state: (items: [SecretID: Data], questions: Int, mostAtOnce: Int, usedMainThread: Bool) {
        lock.withLock { (items, questions, mostAtOnce, usedMainThread) }
    }

    func setAnswer(_ yes: Bool) { lock.withLock { userSaysYes = yes } }

    private func call<T>(mayAsk: Bool, permission: Bool, _ body: (inout [SecretID: Data]) -> T) throws -> T {
        lock.withLock {
            running += 1
            mostAtOnce = max(mostAtOnce, running)
            if Thread.isMainThread { usedMainThread = true }
        }
        defer { lock.withLock { running -= 1 } }
        if permission && lock.withLock({ needsPermission }) {
            guard mayAsk else { throw SecretError.notAllowed }
            lock.withLock { questions += 1 }
            dialog.wait()
            guard lock.withLock({ userSaysYes }) else { throw SecretError.notAllowed }
        }
        return lock.withLock { body(&items) }
    }

    func exists(_ id: SecretID) throws -> Bool { try call(mayAsk: false, permission: false) { $0[id] != nil } }
    func read(_ id: SecretID, mayAsk: Bool) throws -> Data? { try call(mayAsk: mayAsk, permission: true) { $0[id] } }
    func write(_ data: Data, for id: SecretID, mayAsk: Bool) throws { try call(mayAsk: mayAsk, permission: false) { $0[id] = data } }
    func delete(_ id: SecretID, mayAsk: Bool) throws { try call(mayAsk: mayAsk, permission: true) { $0[id] = nil } }
}

@Suite("SecretVault")
@MainActor
struct SecretVaultTests {
    private let login = SecretID(service: "test", account: "login")
    private let key = SecretID(service: "test", account: "key")
    private let value = Data("made-up".utf8)

    private func wait(until condition: () -> Bool) async {
        for _ in 0..<500 where !condition() { try? await Task.sleep(for: .milliseconds(5)) }
        #expect(condition())
    }

    @Test("Looking whether a login exists never asks, and saved items are read once without asking")
    func silent() async throws {
        let locked = SecretVault(backend: FakeKeychain([login: value], needsPermission: true))
        locked.willAsk = { Issue.record("Asked just to look") }
        #expect(try await locked.exists(login))
        #expect(try await locked.exists(key) == false)

        let keychain = FakeKeychain([login: value])
        let vault = SecretVault(backend: keychain)
        vault.willAsk = { Issue.record("Asked without a reason") }
        #expect(try await vault.read(login) == value)
        #expect(try await vault.read(key) == nil)
        #expect(!keychain.state.usedMainThread)
    }

    @Test("While macOS asks, the main thread keeps working and there is only one question")
    func staysResponsive() async throws {
        let keychain = FakeKeychain([login: value], needsPermission: true)
        let vault = SecretVault(backend: keychain)
        var events: [String] = []
        vault.willAsk = { events.append("hide \(keychain.state.questions)") }
        vault.didAsk = { events.append("show") }

        let first = Task { try await vault.read(login) }
        let second = Task { try await vault.read(login) }
        await wait { keychain.state.questions == 1 }
        // This runs on the main thread while the question is still open.
        #expect(events == ["hide 0"])
        try await Task.sleep(for: .milliseconds(50))
        #expect(keychain.state.questions == 1)

        keychain.dialog.signal()
        #expect(try await first.value == value)
        #expect(try await second.value == value)
        #expect(events == ["hide 0", "show"])
        #expect(try await vault.read(login) == value)
        #expect(keychain.state.questions == 1)
        #expect(!keychain.state.usedMainThread)
    }

    @Test("After a no, nothing is deleted and it asks again only when the user wants to")
    func refused() async throws {
        let keychain = FakeKeychain([login: value], needsPermission: true, userSaysYes: false)
        let vault = SecretVault(backend: keychain)
        keychain.dialog.signal()
        await #expect(throws: SecretError.notAllowed) { try await vault.read(login) }
        await #expect(throws: SecretError.notAllowed) { try await vault.read(login) }
        await #expect(throws: SecretError.notAllowed) { try await vault.read(login) }
        #expect(keychain.state.questions == 1)
        #expect(keychain.state.items[login] == value)

        keychain.setAnswer(true)
        vault.allowAskingAgain(login)
        keychain.dialog.signal()
        #expect(try await vault.read(login) == value)
        #expect(keychain.state.questions == 2)
    }

    @Test("Different items are never used at the same time")
    func oneAtATime() async throws {
        let keychain = FakeKeychain([login: value, key: value], needsPermission: true)
        let vault = SecretVault(backend: keychain)
        let first = Task { try await vault.read(login) }
        let second = Task { try await vault.read(key) }
        await wait { keychain.state.questions == 1 }
        try await Task.sleep(for: .milliseconds(50))
        #expect(keychain.state.questions == 1)
        keychain.dialog.signal()
        keychain.dialog.signal()
        _ = try await (first.value, second.value)
        #expect(keychain.state.mostAtOnce == 1)
    }

    @Test("A value saved while macOS was asking is not replaced by the old one")
    func newerValueWins() async throws {
        let keychain = FakeKeychain([login: value], needsPermission: true)
        let vault = SecretVault(backend: keychain)
        let newer = Data("newer".utf8)
        let read = Task { try await vault.read(login) }
        await wait { keychain.state.questions == 1 }
        let write = Task { try await vault.write(newer, for: login) }
        try await Task.sleep(for: .milliseconds(20))
        keychain.dialog.signal()
        _ = try await read.value
        try await write.value
        #expect(try await vault.read(login) == newer)
    }

    @Test("A refused delete keeps the item")
    func refusedDelete() async throws {
        let keychain = FakeKeychain([login: value], needsPermission: true, userSaysYes: false)
        let vault = SecretVault(backend: keychain)
        keychain.dialog.signal()
        await #expect(throws: SecretError.notAllowed) { try await vault.delete(login) }
        #expect(try await vault.exists(login))
    }
}
