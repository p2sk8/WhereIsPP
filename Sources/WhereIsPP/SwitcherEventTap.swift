import Carbon
import CoreGraphics
import Foundation
import WhereIsPPCore

/// Listens for Command Tab before macOS does. It runs on its own thread, so slow work in the app
/// never delays typing. macOS removes it when the app quits or crashes, and its own switcher returns.
final class SwitcherEventTap: @unchecked Sendable {
    /// Called on the main queue.
    private let onAction: @MainActor (SwitcherKeys.Action) -> Void

    private let lock = NSLock()
    // All guarded by `lock`
    private var keys = SwitcherKeys()
    private var port: CFMachPort?
    private var runLoop: CFRunLoop?
    private var waitingSince: [UInt64] = []
    private var generation = 0

    init?(onAction: @escaping @MainActor (SwitcherKeys.Action) -> Void) {
        self.onAction = onAction
        let types: [CGEventType] = [.keyDown, .keyUp, .flagsChanged]
        guard let port = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: types.reduce(0) { $0 | (1 << CGEventMask($1.rawValue)) },
            callback: { _, type, event, info in
                guard let info else { return Unmanaged.passUnretained(event) }
                let tap = Unmanaged<SwitcherEventTap>.fromOpaque(info).takeUnretainedValue()
                return tap.shouldSwallow(type, event) ? nil : Unmanaged.passUnretained(event)
            },
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else { return nil }
        self.port = port

        // The thread keeps `self` alive until `stop()`, so the callback never sees a freed object.
        let ready = DispatchSemaphore(value: 0)
        let thread = Thread {
            let source = CFMachPortCreateRunLoopSource(nil, self.lock.withLock { self.port }, 0)
            CFRunLoopAddSource(CFRunLoopGetCurrent(), source, .commonModes)
            self.lock.withLock { self.runLoop = CFRunLoopGetCurrent() }
            ready.signal()
            CFRunLoopRun()
            withExtendedLifetime(self) {}
        }
        thread.name = "WhereIsPP switcher keys"
        thread.qualityOfService = .userInteractive
        thread.start()
        ready.wait()
    }

    func stop() {
        let (port, runLoop) = lock.withLock {
            defer { self.port = nil; self.runLoop = nil; generation += 1 }
            return (self.port, self.runLoop)
        }
        if let port {
            CGEvent.tapEnable(tap: port, enable: false)
            CFMachPortInvalidate(port)
        }
        if let runLoop { CFRunLoopStop(runLoop) }
    }

    /// The session ended without a key, for example with a click.
    func endSession() {
        lock.withLock { keys.reset() }
    }

    private func shouldSwallow(_ type: CGEventType, _ event: CGEvent) -> Bool {
        lock.lock()
        defer { lock.unlock() }

        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            // Keys may have been missed, so close rather than guess
            if keys.isActive {
                keys.reset()
                send(.cancel)
            }
            if let port { CGEvent.tapEnable(tap: port, enable: true) }
            return false
        }

        // The app has not reacted for half a second. Leave the keyboard to macOS and drop old actions.
        if let oldest = waitingSince.first, DispatchTime.now().uptimeNanoseconds - oldest > 500_000_000 {
            generation += 1
            keys.reset()
            return false
        }

        let code = Int(event.getIntegerValueField(.keyboardEventKeycode))
        let input: SwitcherKeys.Event
        switch type {
        case .keyDown:
            // Password fields: macOS should not send keys here at all, but never open on top of one
            if !keys.isActive, code == SwitcherKeys.Key.tab, IsSecureEventInputEnabled() { return false }
            input = .keyDown(code: code, isRepeat: event.getIntegerValueField(.keyboardEventAutorepeat) != 0)
        case .keyUp: input = .keyUp(code: code)
        case .flagsChanged: input = .modifiersChanged
        default: return false
        }

        let decision = keys.handle(input, modifiers: SwitcherKeys.Modifiers(event.flags))
        if let action = decision.action { send(action) }
        return decision.swallow
    }

    /// Call with `lock` held.
    private func send(_ action: SwitcherKeys.Action) {
        waitingSince.append(DispatchTime.now().uptimeNanoseconds)
        let sentGeneration = generation
        DispatchQueue.main.async {
            let isCurrent = self.lock.withLock {
                self.waitingSince.removeFirst()
                return sentGeneration == self.generation
            }
            MainActor.assumeIsolated { self.onAction(isCurrent ? action : .cancel) }
        }
    }
}

extension SwitcherKeys.Modifiers {
    init(_ flags: CGEventFlags) {
        self = []
        if flags.contains(.maskCommand) { insert(.command) }
        if flags.contains(.maskShift) { insert(.shift) }
        if flags.contains(.maskAlternate) { insert(.option) }
        if flags.contains(.maskControl) { insert(.control) }
    }
}
