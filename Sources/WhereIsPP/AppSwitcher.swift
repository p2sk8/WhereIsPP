import AppKit
import ApplicationServices
import Observation
import UniformTypeIdentifiers
import WhereIsPPCore

/// The Command Tab switcher. It is off until the user turns it on in Settings.
@MainActor
@Observable
final class AppSwitcher {
    private static let enabledKey = "com.personal.whereispp.switcherEnabled.v1"
    private static let showsFinderKey = "com.personal.whereispp.switcherShowsFinder.v1"
    private static let iconSizeKey = "com.personal.whereispp.switcherIconSize.v1"
    /// A quick tap is over before this, so it switches without showing the panel.
    private static let showDelay: TimeInterval = 0.12

    private(set) var status: SwitcherStatus = .off
    private(set) var session: SwitcherSession?
    private(set) var isPanelVisible = false

    var isEnabled: Bool {
        didSet {
            UserDefaults.standard.set(isEnabled, forKey: Self.enabledKey)
            updateStatus()
        }
    }

    var showsFinder: Bool {
        didSet { UserDefaults.standard.set(showsFinder, forKey: Self.showsFinderKey) }
    }

    var iconSize: SwitcherIconSize {
        didSet {
            guard iconSize != oldValue else { return }
            UserDefaults.standard.set(iconSize.rawValue, forKey: Self.iconSizeKey)
            icons = [:]
            prepareIcons()
        }
    }

    /// Set each time the switcher opens, for the screen with the mouse.
    private(set) var layout = SwitcherLayout(appCount: 1, size: .standard, available: CGSize(width: 1440, height: 900))

    @ObservationIgnored private var screen: NSScreen?
    @ObservationIgnored let themeStore: ThemeStore
    @ObservationIgnored private let appWindows = AppWindows()
    @ObservationIgnored private var tap: SwitcherEventTap?
    @ObservationIgnored private var panel: SwitcherPanel?
    @ObservationIgnored private var useOrder = AppUseOrder()
    @ObservationIgnored private var windows: [pid_t: [AppWindows.Window]] = [:]
    @ObservationIgnored private var icons: [pid_t: NSImage] = [:]
    @ObservationIgnored private var showWork: DispatchWorkItem?
    @ObservationIgnored private var releaseTimer: Timer?
    @ObservationIgnored private var permissionTimer: Timer?
    @ObservationIgnored private var runningAppsObservation: NSKeyValueObservation?

    init(themeStore: ThemeStore) {
        self.themeStore = themeStore
        isEnabled = UserDefaults.standard.bool(forKey: Self.enabledKey)
        showsFinder = UserDefaults.standard.bool(forKey: Self.showsFinderKey)
        iconSize = UserDefaults.standard.string(forKey: Self.iconSizeKey).flatMap(SwitcherIconSize.init) ?? .standard
    }

    func start() {
        useOrder = AppUseOrder(Self.appsFrontToBack())
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            guard let pid = app?.processIdentifier else { return }
            MainActor.assumeIsolated {
                guard let self else { return }
                self.useOrder.touch(pid)
                self.rememberWindows()
            }
        }
        center.addObserver(forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.rememberWindows() }
        }
        // The launch notification skips menu bar apps, and other switchers are menu bar apps
        runningAppsObservation = NSWorkspace.shared.observe(\.runningApplications) { [weak self] _, _ in
            DispatchQueue.main.async { MainActor.assumeIsolated { self?.runningAppsChanged() } }
        }
        updateStatus()
    }

    func stop() {
        cancel()
        tap?.stop()
        tap = nil
    }

    // MARK: - Turning on and off

    /// Shows the macOS question about Accessibility. Only call it after a click.
    func askForPermission() {
        // The value of kAXTrustedCheckOptionPrompt, which Swift 6 does not allow reading directly
        _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
    }

    func updateStatus() {
        var next = SwitcherStatus.decide(
            isEnabled: isEnabled,
            isTrusted: AXIsProcessTrusted(),
            runningBundleIDs: NSWorkspace.shared.runningApplications.compactMap(\.bundleIdentifier)
        )
        if next == .on, tap == nil {
            tap = SwitcherEventTap { [weak self] in self?.handle($0) }
            if tap == nil { next = .failed }
            if panel == nil { panel = SwitcherPanel(switcher: self) }
            prepareIcons()
        } else if next != .on {
            cancel()
            tap?.stop()
            tap = nil
            appWindows.forgetAll()
        }
        if status != next { status = next }
        watchPermission()
    }

    /// Windows can be read only while their Space is showing, so look when the front app or Space changes.
    private func rememberWindows() {
        guard status == .on, let front = NSWorkspace.shared.frontmostApplication,
              front.activationPolicy == .regular else { return }
        appWindows.read(pid: front.processIdentifier)
    }

    /// macOS has no notification for the permission, so look every 2 seconds while the switcher is on.
    private func watchPermission() {
        guard isEnabled else {
            permissionTimer?.invalidate()
            permissionTimer = nil
            return
        }
        guard permissionTimer == nil else { return }
        let timer = Timer(timeInterval: 2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.updateStatus() }
        }
        timer.tolerance = 0.5
        RunLoop.main.add(timer, forMode: .common)
        permissionTimer = timer
    }

    private func runningAppsChanged() {
        updateStatus()
        let running = Set(NSWorkspace.shared.runningApplications.map(\.processIdentifier))
        for pid in useOrder.ids where !running.contains(pid) { useOrder.remove(pid) }
        appWindows.forget(keeping: running)
        icons = icons.filter { running.contains($0.key) }
        prepareIcons()
        guard let session else { return }
        for app in session.apps where !running.contains(app.id) {
            if self.session?.remove(id: app.id) == false { return cancel() }
        }
        if self.session?.apps.count != session.apps.count {
            updateLayout()
            if isPanelVisible { placePanel() }
        }
        loadSelectedWindows()
    }

    // MARK: - Keys

    private func handle(_ action: SwitcherKeys.Action) {
        switch action {
        case .begin(let delta): begin(delta)
        case .move(let delta):
            session?.move(delta)
            loadSelectedWindows()
        case .moveWindow(let delta): session?.moveWindow(delta)
        case .toggleHidden: toggleHidden()
        case .quit: quitSelected()
        case .commit: commit()
        case .cancel: cancel()
        }
    }

    private func begin(_ delta: Int) {
        close()
        let running = NSWorkspace.shared.runningApplications
            .filter {
                $0.activationPolicy == .regular && !$0.isTerminated
                    && SwitcherApp.isListed(bundleID: $0.bundleIdentifier, showsFinder: showsFinder)
            }
        let byID = Dictionary(running.map { ($0.processIdentifier, $0) }, uniquingKeysWith: { first, _ in first })
        let apps = useOrder.sorted(running.map(\.processIdentifier)).compactMap { byID[$0] }.map {
            SwitcherApp(id: $0.processIdentifier, name: $0.localizedName ?? "App", isHidden: $0.isHidden)
        }
        session = SwitcherSession(apps: apps, frontID: NSWorkspace.shared.frontmostApplication?.processIdentifier, delta: delta)
        guard session != nil else {
            tap?.endSession()
            return
        }
        let mouse = NSEvent.mouseLocation
        screen = NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main
        updateLayout()
        loadSelectedWindows()

        let work = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated { self?.showPanel() }
        }
        showWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.showDelay, execute: work)
        watchForRelease()
    }

    /// If the release of Command never arrives, the panel must not stay open.
    private func watchForRelease() {
        let timer = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.session != nil,
                      !CGEventSource.flagsState(.combinedSessionState).contains(.maskCommand) else { return }
                self.commit()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        releaseTimer = timer
    }

    private func showPanel() {
        guard session != nil, let panel else { return }
        isPanelVisible = true
        placePanel()
        panel.orderFrontRegardless()
    }

    private func updateLayout() {
        guard let session, let screen else { return }
        layout = SwitcherLayout(appCount: session.apps.count, size: iconSize, available: screen.visibleFrame.size)
    }

    private func placePanel() {
        guard let screen else { return }
        panel?.setFrame(layout.frame(screen: screen.frame, visible: screen.visibleFrame), display: true)
    }

    func icon(for pid: pid_t) -> NSImage {
        if let icon = icons[pid] { return icon }
        let source = NSRunningApplication(processIdentifier: pid)?.icon ?? NSWorkspace.shared.icon(for: .applicationBundle)
        let icon = Self.sharpIcon(source, points: iconSize.points)
        icons[pid] = icon
        return icon
    }

    /// Draws the icon once in the size it is shown. Without this, a big icon can be a stretched 32 point one.
    static func sharpIcon(_ source: NSImage, points: CGFloat) -> NSImage {
        let pixels = Int(points * (NSScreen.screens.map(\.backingScaleFactor).max() ?? 2))
        guard let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        ), let context = NSGraphicsContext(bitmapImageRep: bitmap) else { return source }
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = context
        context.imageInterpolation = .high
        source.draw(in: NSRect(x: 0, y: 0, width: pixels, height: pixels))
        let size = NSSize(width: points, height: points)
        bitmap.size = size
        let icon = NSImage(size: size)
        icon.addRepresentation(bitmap)
        return icon
    }

    /// Draws missing icons ahead of time, one per turn, so opening the switcher does not wait for them.
    private func prepareIcons() {
        guard tap != nil, let app = NSWorkspace.shared.runningApplications.first(where: {
            $0.activationPolicy == .regular && !$0.isTerminated && icons[$0.processIdentifier] == nil
        }) else { return }
        _ = icon(for: app.processIdentifier)
        DispatchQueue.main.async { [weak self] in
            MainActor.assumeIsolated { self?.prepareIcons() }
        }
    }

    // MARK: - Actions

    func choose(app id: Int32, window: Int? = nil) {
        session?.select(id: id)
        if let window { session?.chooseWindow(window) }
        commit()
    }

    private func commit() {
        guard let session else { return cancel() }
        let pid = session.selected.id
        let window = session.chosenWindow.flatMap { index in
            windows[pid].flatMap { $0.indices.contains(index) ? $0[index] : nil }
        }
        cancel()
        appWindows.bringForward(pid: pid, window: window)
    }

    private func cancel() {
        tap?.endSession()
        close()
    }

    /// Closes the panel. The key listener may already be in the next session, so it is not touched.
    private func close() {
        showWork?.cancel()
        showWork = nil
        releaseTimer?.invalidate()
        releaseTimer = nil
        session = nil
        windows = [:]
        if isPanelVisible {
            isPanelVisible = false
            panel?.orderOut(nil)
        }
    }

    func toggleHidden() {
        guard let selected = session?.selected,
              let app = NSRunningApplication(processIdentifier: selected.id) else { return }
        _ = selected.isHidden ? app.unhide() : app.hide()
        session?.setHidden(!selected.isHidden, for: selected.id)
    }

    /// Asks the app to quit, as its own menu does, so it can still ask about unsaved work.
    func quitSelected() {
        guard let selected = session?.selected, !selected.isQuitting,
              let app = NSRunningApplication(processIdentifier: selected.id),
              app.bundleIdentifier != SwitcherApp.finderBundleID else { return }
        if app.terminate() { session?.setQuitting(for: selected.id) }
    }

    private func loadSelectedWindows() {
        guard let selected = session?.selected, selected.windowTitles == nil else { return }
        appWindows.read(pid: selected.id) { [weak self] found in
            guard let self, self.session != nil else { return }
            // A second answer must not change the list under a window that is already chosen
            guard self.windows[selected.id] == nil else { return }
            self.windows[selected.id] = found
            self.session?.setWindowTitles(found.map { $0.title.isEmpty ? "Untitled window" : $0.title }, for: selected.id)
        }
    }

    /// The order before the switcher has seen any app change. This needs no permission.
    private static func appsFrontToBack() -> [pid_t] {
        let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
        var order: [pid_t] = []
        for window in list where window[kCGWindowLayer as String] as? Int == 0 {
            if let pid = window[kCGWindowOwnerPID as String] as? pid_t, !order.contains(pid) { order.append(pid) }
        }
        return order
    }
}
