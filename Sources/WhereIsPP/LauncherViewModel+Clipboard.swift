import AppKit
import WhereIsPPCore

/// The two lists of the clipboard view.
enum ClipTab: CaseIterable {
    case history, screenshots

    var title: String {
        switch self {
        case .history: return "Clipboard"
        case .screenshots: return "Screenshots"
        }
    }

    var symbolName: String {
        switch self {
        case .history: return "doc.on.clipboard.fill"
        case .screenshots: return "camera.viewfinder"
        }
    }
}

extension LauncherViewModel {
    static let screenshotColumns = 4

    var isInClipMode: Bool { clipTab != nil }

    var needsClipboardConsent: Bool { clipTab == .history && !clipboard.isEnabled }

    var clipItems: [ClipboardItem] {
        // Reading `items` makes the view update when something new is copied.
        clipboard.items.isEmpty ? [] : clipboard.store.search(query)
    }

    var screenshotItems: [ScreenshotItem] {
        guard case .found(let items) = screenshots else { return [] }
        let text = query.trimmingCharacters(in: .whitespaces)
        return text.isEmpty ? items : items.filter { $0.url.lastPathComponent.localizedStandardContains(text) }
    }

    private var clipCount: Int {
        clipTab == .screenshots ? screenshotItems.count : (needsClipboardConsent ? 0 : clipItems.count)
    }

    // MARK: - Opening and closing

    func enterClipMode(_ tab: ClipTab, search: String = "") {
        cancelSearchTasks()
        clipTab = tab
        query = search
        refreshClipMode()
        onPreferredHeightChange?(preferredHeight)
    }

    func exitClipMode() {
        leaveClipMode()
        query = ""
        restartSearch()
    }

    func leaveClipMode() {
        clipTab = nil
        clipClearArmed = false
        screenshotTask?.cancel()
        screenshots = nil
        ThumbnailCache.shared.clear()
    }

    func toggleClipTab() {
        enterClipMode(clipTab == .history ? .screenshots : .history)
    }

    /// Runs each time the view is shown, so the lists are current.
    func refreshClipMode() {
        clipIndex = 0
        clipClearArmed = false
        switch clipTab {
        case .history: clipboard.removeExpired()
        case .screenshots: loadScreenshots()
        case nil: break
        }
    }

    private func loadScreenshots() {
        screenshotTask?.cancel()
        let finder = screenshotFinder()
        screenshotTask = Task { [weak self] in
            // In the background, because macOS may stop here to ask the user for access to the folder.
            let result = await Task.detached(priority: .userInitiated) { finder.find() }.value
            guard !Task.isCancelled else { return }
            self?.screenshots = result
            if case .found(let items) = result {
                self?.latestScreenshot = items.first
            }
        }
    }

    /// Loads only the newest screenshot in the background for the empty-search home page.
    func refreshLatestScreenshot() {
        latestScreenshotTask?.cancel()
        let finder = screenshotFinder()
        latestScreenshotTask = Task { [weak self] in
            let latest = await Task.detached(priority: .utility) { finder.findLatest() }.value
            guard !Task.isCancelled, let self else { return }
            if self.latestScreenshot != latest {
                self.latestScreenshot = latest
                if !self.isInAIMode && !self.isInVocabMode && !self.isInClipMode
                    && self.expandedDictionary == nil
                    && self.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    self.restartSearch()
                }
            }
        }
    }

    // MARK: - Keyboard

    func moveClipSelection(_ step: Int) {
        guard clipCount > 0 else { return }
        clipClearArmed = false
        clipIndex = (clipIndex + step + clipCount) % clipCount
    }

    func moveScreenshotRow(_ rows: Int) {
        let target = clipIndex + rows * Self.screenshotColumns
        if screenshotItems.indices.contains(target) { clipIndex = target }
    }

    func activateClipSelection(at index: Int? = nil, alternate: Bool = false, dismiss: Bool = true) {
        if needsClipboardConsent {
            if index == nil && dismiss { clipboard.turnOn() }
            return
        }
        let index = index ?? clipIndex
        if clipTab == .screenshots {
            guard screenshotItems.indices.contains(index) else { return }
            let shot = screenshotItems[index]
            if alternate { showInFinder(shot) } else { copyScreenshot(shot, dismiss: dismiss) }
        } else if clipItems.indices.contains(index) {
            copyClip(clipItems[index], dismiss: dismiss)
        }
    }

    // MARK: - Actions

    func copyClip(_ item: ClipboardItem, dismiss: Bool = true) {
        guard clipboard.copy(item) else {
            showToast("Could not read this item")
            return
        }
        clipIndex = 0
        showToast("Copied", dismissAfter: dismiss)
    }

    func copyScreenshot(_ shot: ScreenshotItem, dismiss: Bool = true) {
        Task { [weak self] in
            let png = await Task.detached(priority: .userInitiated) {
                (try? Data(contentsOf: shot.url)).flatMap { ImageFile.png(from: $0)?.data }
            }.value
            guard let self else { return }
            guard let png else {
                self.showToast("Could not read this screenshot")
                return
            }
            self.clipboard.copy(png: png)
            self.showToast("Copied screenshot", dismissAfter: dismiss)
        }
    }

    func showInFinder(_ shot: ScreenshotItem) {
        NSWorkspace.shared.activateFileViewerSelecting([shot.url])
        onRequestHide?()
    }

    func deleteClip(_ item: ClipboardItem) {
        clipboard.remove(item)
        clipIndex = min(clipIndex, max(0, clipItems.count - 1))
        showToast("Deleted")
    }

    func deleteSelectedClip() {
        guard clipTab == .history, !needsClipboardConsent, clipItems.indices.contains(clipIndex) else { return }
        deleteClip(clipItems[clipIndex])
    }

    /// The first call asks, the second one deletes everything.
    func clearClips() {
        guard clipTab == .history, !clipboard.items.isEmpty else { return }
        guard clipClearArmed else {
            clipClearArmed = true
            return
        }
        clipClearArmed = false
        clipboard.removeAll()
        ThumbnailCache.shared.clear()
        showToast("Cleared history")
    }

    func toggleClipPause() {
        guard clipTab == .history, clipboard.isEnabled else { return }
        clipboard.setPaused(!clipboard.isPaused)
        showToast(clipboard.isPaused ? "Paused" : "Saving again")
    }

    func openFolderPrivacySettings() {
        openPrivacySettings("Privacy_FilesAndFolders")
    }

    func openPrivacySettings(_ section: String) {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(section)") else { return }
        NSWorkspace.shared.open(url)
        onRequestHide?()
    }
}
