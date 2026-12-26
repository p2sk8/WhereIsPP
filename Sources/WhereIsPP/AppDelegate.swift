import AppKit
import Carbon
import SwiftUI
import WhereIsPPCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private let aiSettings = AISettings()
    private let themeStore = ThemeStore()
    private let inMyLifeStore = InMyLifeStore()
    private lazy var viewModel = LauncherViewModel(
        aiSettings: aiSettings,
        themeStore: themeStore,
        inMyLifeStore: inMyLifeStore
    )
    private lazy var aiSettingsWindowController = AISettingsWindowController(
        settings: aiSettings,
        inMyLifeStore: inMyLifeStore,
        switcher: switcher
    )
    private lazy var switcher = AppSwitcher(themeStore: themeStore)
    private var panel: LauncherPanel!
    private var hotKeyManager: GlobalHotKeyManager!
    private var statusBarController: StatusBarController!
    private var hostingController: NSHostingController<LauncherView>!
    private var keyMonitor: Any?
    private var focusTrigger: Int = 0
    private var hidForKeychainQuestion = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupMainMenu()
        setupPanel()
        setupCallbacks()
        setupHotKey()
        setupStatusBar()
        installLocalKeyMonitor()
        viewModel.clipboard.start()
        switcher.start()
    }

    func applicationWillTerminate(_ notification: Notification) {
        hotKeyManager?.invalidate()
        switcher.stop()
        if let keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
        }
    }

    // MARK: - Setup

    private func setupMainMenu() {
        let mainMenu = NSMenu()

        let appMenuItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "Quit WhereIsPP", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appMenuItem.submenu = appMenu
        mainMenu.addItem(appMenuItem)

        let editMenuItem = NSMenuItem()
        let editMenu = NSMenu(title: "Edit")
        editMenu.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        editMenu.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editMenuItem.submenu = editMenu
        mainMenu.addItem(editMenuItem)

        NSApplication.shared.mainMenu = mainMenu
    }

    private func setupPanel() {
        let initialRect = NSRect(x: 0, y: 0, width: LauncherPanel.panelWidth, height: 56)
        panel = LauncherPanel(contentRect: initialRect)
        panel.delegate = self

        let rootView = LauncherView(viewModel: viewModel, focusTrigger: focusTrigger)
        hostingController = NSHostingController(rootView: rootView)
        hostingController.view.wantsLayer = true
        hostingController.view.layer?.backgroundColor = NSColor.clear.cgColor
        panel.contentViewController = hostingController
    }

    private func setupCallbacks() {
        // macOS is about to ask about the keychain. The launcher floats above other windows and takes
        // the keyboard, so it steps aside and comes back after the answer.
        SecretVault.app.willAsk = { [weak self] in
            guard let self, self.panel.isVisible else { return }
            self.hidForKeychainQuestion = true
            self.hidePanel()
        }
        SecretVault.app.didAsk = { [weak self] in
            guard let self, self.hidForKeychainQuestion else { return }
            self.hidForKeychainQuestion = false
            if !self.panel.isVisible { self.showPanel(keepSession: true) }
        }
        viewModel.onRequestHide = { [weak self] in
            self?.hidePanel()
        }
        viewModel.onPreferredHeightChange = { [weak self] height in
            self?.panel.updateHeightAnchoredTop(height)
        }
        viewModel.onOpenSettings = { [weak self] tab in
            self?.aiSettingsWindowController.show(tab: tab)
        }
    }

    private func setupHotKey() {
        hotKeyManager = GlobalHotKeyManager { [weak self] in
            self?.togglePanel()
        }
    }

    private func setupStatusBar() {
        statusBarController = StatusBarController(
            onOpenLauncher: { [weak self] in
                self?.showPanel()
            },
            onOpenAISettings: { [weak self] in
                self?.aiSettingsWindowController.show(tab: .ai)
            },
            onOpenInMyLifeSettings: { [weak self] in
                self?.aiSettingsWindowController.show(tab: .inMyLife)
            },
            onOpenSwitcherSettings: { [weak self] in
                self?.aiSettingsWindowController.show(tab: .switcher)
            },
            onSelectTheme: { [weak self] theme in
                self?.themeStore.selectedTheme = theme
            },
            onSelectResetTimeout: { [weak self] timeout in
                self?.themeStore.sessionResetTimeout = timeout
            },
            onToggleMascot: { [weak self] in
                guard let self else { return }
                self.themeStore.showMascot.toggle()
            },
            onSelectHotKey: { [weak self] option in
                self?.hotKeyManager.select(option: option)
            },
            onReindex: { [weak self] in
                IconCache.shared.clear()
                self?.viewModel.reindexApps()
            },
            onQuit: {
                NSApplication.shared.terminate(nil)
            },
            hotKeyStateProvider: { [weak self] in
                guard let manager = self?.hotKeyManager else { return (.commandSpace, false) }
                return (manager.currentOption, manager.isRegistered)
            },
            themeProvider: { [weak self] in
                self?.themeStore.selectedTheme ?? .p2sk8Cobalt
            },
            resetTimeoutProvider: { [weak self] in
                self?.themeStore.sessionResetTimeout ?? .threeMinutes
            },
            mascotEnabledProvider: { [weak self] in
                self?.themeStore.showMascot ?? true
            },
            appCountProvider: { [weak self] in
                self?.viewModel.indexedAppCount ?? 0
            },
            aiProviderNameProvider: { [weak self] in
                self?.aiSettings.selectedProvider.displayName ?? "Gemini"
            },
            inMyLifeConnectedProvider: { [weak self] in
                self?.inMyLifeStore.isConnected == true
            },
            switcherStatusProvider: { [weak self] in
                self?.switcher.status ?? .off
            }
        )
    }

    // MARK: - Panel Visibility

    func togglePanel() {
        if panel.isVisible {
            hidePanel()
        } else {
            showPanel()
        }
    }

    func showPanel(keepSession: Bool = false) {
        let estimatedCardHeight = max(viewModel.preferredCardHeight, 476)
        let mascotSpace = panel.availableMascotSpace(cardHeight: estimatedCardHeight)
        viewModel.prepareForDisplay(keepSession: keepSession, mascotSpace: mascotSpace)
        focusTrigger += 1
        hostingController.rootView = LauncherView(viewModel: viewModel, focusTrigger: focusTrigger)

        panel.positionOnActiveScreen(height: viewModel.preferredHeight)
        NSApplication.shared.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
    }

    func hidePanel() {
        viewModel.markHidden()
        panel.orderOut(nil)
        NSApplication.shared.hide(nil)
    }

    func windowDidResignKey(_ notification: Notification) {
        if panel.isVisible {
            viewModel.markHidden()
            panel.orderOut(nil)
        }
    }

    // MARK: - Keyboard Navigation

    private func installLocalKeyMonitor() {
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, self.panel.isVisible else { return event }
            return self.handleKeyDown(event) ? nil : event
        }
    }

    private func handleKeyDown(_ event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        let keyCode = Int(event.keyCode)

        // Escape
        if keyCode == kVK_Escape {
            viewModel.handleEscape()
            return true
        }

        // Tab autocomplete for slash commands
        if keyCode == kVK_Tab && flags.isEmpty {
            return viewModel.handleTab()
        }

        if viewModel.isInClipMode {
            // Cmd+D deletes the selected item, Cmd+K clears all, Cmd+P pauses
            if flags == .command && keyCode == kVK_ANSI_D {
                viewModel.deleteSelectedClip()
                return true
            }
            if flags == .command && keyCode == kVK_ANSI_K {
                viewModel.clearClips()
                return true
            }
            if flags == .command && keyCode == kVK_ANSI_P {
                viewModel.toggleClipPause()
                return true
            }
            // Left and right move between screenshots, unless there is search text to move in
            if viewModel.clipTab == .screenshots && viewModel.query.isEmpty {
                if keyCode == kVK_LeftArrow || keyCode == kVK_RightArrow {
                    viewModel.moveClipSelection(keyCode == kVK_RightArrow ? 1 : -1)
                    return true
                }
            }
        }

        // Cmd+K to clear AI chat history
        if flags == .command && keyCode == kVK_ANSI_K && viewModel.isInAIMode {
            viewModel.clearAIChat()
            return true
        }

        // Cmd+L to save selected/expanded Dictionary word to Learning in In My Life
        if flags == .command && keyCode == kVK_ANSI_L {
            if viewModel.saveSelectedDictionaryToLearning() {
                return true
            }
        }

        // Up / Down arrows or Ctrl+P / Ctrl+N
        if !viewModel.isInAIMode && !viewModel.isInVocabMode {
            if keyCode == kVK_DownArrow || (flags == .control && keyCode == kVK_ANSI_N) {
                viewModel.moveSelection(delta: 1)
                return true
            }
            if keyCode == kVK_UpArrow || (flags == .control && keyCode == kVK_ANSI_P) {
                viewModel.moveSelection(delta: -1)
                return true
            }
        }

        // Return / Enter (with optional Cmd modifier)
        if keyCode == kVK_Return || keyCode == kVK_ANSI_KeypadEnter {
            let isAlternate = flags.contains(.command)
            viewModel.activateSelected(alternate: isAlternate)
            return true
        }

        // Cmd+C when no text is selected in the search field -> copy selected result
        if flags == .command && keyCode == kVK_ANSI_C {
            if let textView = panel.firstResponder as? NSTextView, textView.selectedRange().length > 0 {
                return false
            }
            if viewModel.isInAIMode || viewModel.isInVocabMode || viewModel.isInClipMode || viewModel.expandedDictionary != nil || !viewModel.results.isEmpty {
                viewModel.copySelected()
                return true
            }
        }

        // Cmd+1 through Cmd+9 quick activation
        if flags == .command, let quickIndex = quickNumberIndex(for: keyCode) {
            viewModel.activateQuickIndex(quickIndex)
            return true
        }

        return false
    }

    private func quickNumberIndex(for keyCode: Int) -> Int? {
        switch keyCode {
        case kVK_ANSI_1: return 1
        case kVK_ANSI_2: return 2
        case kVK_ANSI_3: return 3
        case kVK_ANSI_4: return 4
        case kVK_ANSI_5: return 5
        case kVK_ANSI_6: return 6
        case kVK_ANSI_7: return 7
        case kVK_ANSI_8: return 8
        case kVK_ANSI_9: return 9
        default: return nil
        }
    }
}
