import AppKit
@preconcurrency import ApplicationServices

/// Reads window titles and brings windows forward with the Accessibility permission only.
/// Calls can wait on a slow app, so they never run on the main thread.
///
/// macOS lists only the windows on the Space you are looking at. A full screen window has its own
/// Space, so windows seen earlier are remembered, and the app's main window is always asked for.
final class AppWindows: @unchecked Sendable {
    struct Window: @unchecked Sendable {
        let element: AXUIElement
        let title: String
    }

    private let readQueue = DispatchQueue(label: "WhereIsPP.switcher.read", qos: .userInteractive, attributes: .concurrent)
    private let switchQueue = DispatchQueue(label: "WhereIsPP.switcher.switch", qos: .userInteractive)
    private let lock = NSLock()
    // Guarded by `lock`
    private var remembered: [pid_t: [AXUIElement]] = [:]
    private var switchCount = 0

    func read(pid: pid_t, completion: (@MainActor ([Window]) -> Void)? = nil) {
        readQueue.async {
            let windows = self.windows(of: pid)
            guard let completion else { return }
            DispatchQueue.main.async { MainActor.assumeIsolated { completion(windows) } }
        }
    }

    func forget(keeping running: Set<pid_t>) {
        lock.withLock { remembered = remembered.filter { running.contains($0.key) } }
    }

    func forgetAll() {
        lock.withLock { remembered = [:] }
    }

    /// Brings the app forward. With a window, that window comes first; without one, the app decides.
    func bringForward(pid: pid_t, window: Window?) {
        let count = lock.withLock { switchCount += 1; return switchCount }
        switchQueue.async {
            let app = Self.element(for: pid)
            if Self.value(app, kAXHiddenAttribute) as? Bool == true {
                Self.set(app, kAXHiddenAttribute, false)
            }
            var target = window?.element
            if target == nil {
                // An app with only minimized windows would come forward with nothing to see
                let windows = self.windows(of: pid)
                if !windows.isEmpty, windows.allSatisfy({ Self.isMinimized($0.element) }) { target = windows[0].element }
            }
            if let target {
                if Self.isMinimized(target) { Self.set(target, kAXMinimizedAttribute, false) }
                Self.set(target, kAXMainAttribute, true)
                AXUIElementPerformAction(target, kAXRaiseAction as CFString)
            }
            Self.set(app, kAXFrontmostAttribute, true)

            // Try the other way if the app did not come forward, unless the user has switched again
            self.switchQueue.asyncAfter(deadline: .now() + 0.25) {
                guard self.lock.withLock({ self.switchCount }) == count,
                      Self.value(app, kAXFrontmostAttribute) as? Bool != true else { return }
                NSRunningApplication(processIdentifier: pid)?.activate()
            }
        }
    }

    private func windows(of pid: pid_t) -> [Window] {
        let app = Self.element(for: pid)
        var found = Self.value(app, kAXWindowsAttribute) as? [AXUIElement] ?? []
        for name in [kAXFocusedWindowAttribute, kAXMainWindowAttribute] {
            if let window = Self.value(app, name), CFGetTypeID(window) == AXUIElementGetTypeID() {
                found.append(window as! AXUIElement)
            }
        }
        found += lock.withLock { remembered[pid] ?? [] }

        var unique: [AXUIElement] = []
        for window in found where !unique.contains(where: { CFEqual($0, window) }) { unique.append(window) }

        // A closed window answers nothing here, so it drops out of the list and the memory
        let windows = unique.compactMap { window -> Window? in
            AXUIElementSetMessagingTimeout(window, 0.25)
            let subrole = Self.value(window, kAXSubroleAttribute) as? String
            guard subrole == kAXStandardWindowSubrole || subrole == kAXDialogSubrole
                    || Self.value(window, "AXFullScreen") as? Bool == true else { return nil }
            return Window(element: window, title: Self.value(window, kAXTitleAttribute) as? String ?? "")
        }
        lock.withLock { remembered[pid] = windows.map(\.element) }
        return windows
    }

    private static func element(for pid: pid_t) -> AXUIElement {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.25)
        return app
    }

    private static func isMinimized(_ window: AXUIElement) -> Bool {
        value(window, kAXMinimizedAttribute) as? Bool == true
    }

    private static func value(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
        var result: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, name as CFString, &result) == .success ? result : nil
    }

    private static func set(_ element: AXUIElement, _ name: String, _ on: Bool) {
        AXUIElementSetAttributeValue(element, name as CFString, on ? kCFBooleanTrue : kCFBooleanFalse)
    }
}
