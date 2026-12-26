import AppKit
import WhereIsPPCore

@MainActor
final class StatusBarController: NSObject, NSMenuDelegate {
    private let statusItem: NSStatusItem
    private let menu = NSMenu()

    private let onOpenLauncher: () -> Void
    private let onOpenAISettings: () -> Void
    private let onOpenInMyLifeSettings: () -> Void
    private let onOpenSwitcherSettings: () -> Void
    private let onSelectTheme: (AppTheme) -> Void
    private let onSelectResetTimeout: (SessionResetTimeout) -> Void
    private let onToggleMascot: () -> Void
    private let onSelectHotKey: (HotKeyOption) -> Void
    private let onReindex: () -> Void
    private let onQuit: () -> Void
    private let hotKeyStateProvider: () -> (option: HotKeyOption, isRegistered: Bool)
    private let themeProvider: () -> AppTheme
    private let resetTimeoutProvider: () -> SessionResetTimeout
    private let mascotEnabledProvider: () -> Bool
    private let appCountProvider: () -> Int
    private let aiProviderNameProvider: () -> String
    private let inMyLifeConnectedProvider: () -> Bool
    private let switcherStatusProvider: () -> SwitcherStatus

    init(
        onOpenLauncher: @escaping () -> Void,
        onOpenAISettings: @escaping () -> Void,
        onOpenInMyLifeSettings: @escaping () -> Void,
        onOpenSwitcherSettings: @escaping () -> Void,
        onSelectTheme: @escaping (AppTheme) -> Void,
        onSelectResetTimeout: @escaping (SessionResetTimeout) -> Void,
        onToggleMascot: @escaping () -> Void,
        onSelectHotKey: @escaping (HotKeyOption) -> Void,
        onReindex: @escaping () -> Void,
        onQuit: @escaping () -> Void,
        hotKeyStateProvider: @escaping () -> (option: HotKeyOption, isRegistered: Bool),
        themeProvider: @escaping () -> AppTheme,
        resetTimeoutProvider: @escaping () -> SessionResetTimeout,
        mascotEnabledProvider: @escaping () -> Bool,
        appCountProvider: @escaping () -> Int,
        aiProviderNameProvider: @escaping () -> String,
        inMyLifeConnectedProvider: @escaping () -> Bool,
        switcherStatusProvider: @escaping () -> SwitcherStatus
    ) {
        self.onOpenLauncher = onOpenLauncher
        self.onOpenAISettings = onOpenAISettings
        self.onOpenInMyLifeSettings = onOpenInMyLifeSettings
        self.onOpenSwitcherSettings = onOpenSwitcherSettings
        self.onSelectTheme = onSelectTheme
        self.onSelectResetTimeout = onSelectResetTimeout
        self.onToggleMascot = onToggleMascot
        self.onSelectHotKey = onSelectHotKey
        self.onReindex = onReindex
        self.onQuit = onQuit
        self.hotKeyStateProvider = hotKeyStateProvider
        self.themeProvider = themeProvider
        self.resetTimeoutProvider = resetTimeoutProvider
        self.mascotEnabledProvider = mascotEnabledProvider
        self.appCountProvider = appCountProvider
        self.aiProviderNameProvider = aiProviderNameProvider
        self.inMyLifeConnectedProvider = inMyLifeConnectedProvider
        self.switcherStatusProvider = switcherStatusProvider

        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        super.init()

        if let button = statusItem.button {
            let image = NSImage(systemSymbolName: "sparkle.magnifyingglass", accessibilityDescription: "WhereIsPP")
            image?.isTemplate = true
            button.image = image
            button.toolTip = "WhereIsPP"
        }

        menu.delegate = self
        statusItem.menu = menu
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        let hotKeyState = hotKeyStateProvider()

        let openItem = NSMenuItem(
            title: "Open WhereIsPP (\(hotKeyState.option.displayName))",
            action: #selector(handleOpen),
            keyEquivalent: ""
        )
        openItem.target = self
        menu.addItem(openItem)

        if !hotKeyState.isRegistered {
            let warningItem = NSMenuItem(
                title: "⚠ \(hotKeyState.option.displayName) conflict — disable Spotlight/Raycast shortcut",
                action: nil,
                keyEquivalent: ""
            )
            warningItem.isEnabled = false
            menu.addItem(warningItem)
        }

        menu.addItem(.separator())

        // AI Settings
        let aiSettingsItem = NSMenuItem(
            title: "AI Settings (\(aiProviderNameProvider()))…",
            action: #selector(handleOpenAISettings),
            keyEquivalent: ","
        )
        aiSettingsItem.target = self
        menu.addItem(aiSettingsItem)

        // In My Life Connection
        let inMyLifeStatus = inMyLifeConnectedProvider() ? "Connected" : "Connect…"
        let inMyLifeItem = NSMenuItem(
            title: "In My Life (\(inMyLifeStatus))",
            action: #selector(handleOpenInMyLifeSettings),
            keyEquivalent: ""
        )
        inMyLifeItem.target = self
        menu.addItem(inMyLifeItem)

        // App switcher
        let switcherItem = NSMenuItem(
            title: "App Switcher (\(switcherStatusProvider().menuText))…",
            action: #selector(handleOpenSwitcherSettings),
            keyEquivalent: ""
        )
        switcherItem.target = self
        menu.addItem(switcherItem)

        // Theme submenu
        let activeTheme = themeProvider()
        let themeSubmenuItem = NSMenuItem(title: "Theme (\(activeTheme.displayName))", action: nil, keyEquivalent: "")
        let themeSubmenu = NSMenu()
        for theme in AppTheme.allCases {
            let item = NSMenuItem(
                title: theme.displayName,
                action: #selector(handleThemeChoice(_:)),
                keyEquivalent: ""
            )
            item.target = self
            item.representedObject = theme.rawValue
            item.state = (theme == activeTheme) ? .on : .off
            themeSubmenu.addItem(item)
        }
        themeSubmenuItem.submenu = themeSubmenu
        menu.addItem(themeSubmenuItem)

        // Mini Mascot toggle
        let mascotItem = NSMenuItem(
            title: "Show Mini Character",
            action: #selector(handleToggleMascot),
            keyEquivalent: ""
        )
        mascotItem.target = self
        mascotItem.state = mascotEnabledProvider() ? .on : .off
        menu.addItem(mascotItem)

        // Reset Search After submenu
        let activeReset = resetTimeoutProvider()
        let resetSubmenuItem = NSMenuItem(title: "Reset Search After (\(activeReset.displayName))", action: nil, keyEquivalent: "")
        let resetSubmenu = NSMenu()
        for option in SessionResetTimeout.allCases {
            let item = NSMenuItem(
                title: option.displayName,
                action: #selector(handleResetTimeoutChoice(_:)),
                keyEquivalent: ""
            )
            item.target = self
            item.representedObject = option.rawValue
            item.state = (option == activeReset) ? .on : .off
            resetSubmenu.addItem(item)
        }
        resetSubmenuItem.submenu = resetSubmenu
        menu.addItem(resetSubmenuItem)

        // Hotkey submenu
        let hotKeySubmenuItem = NSMenuItem(title: "Global Hotkey", action: nil, keyEquivalent: "")
        let hotKeySubmenu = NSMenu()
        for option in HotKeyOption.allCases {
            let item = NSMenuItem(
                title: option.displayName,
                action: #selector(handleHotKeyChoice(_:)),
                keyEquivalent: ""
            )
            item.target = self
            item.representedObject = option.rawValue
            item.state = (option == hotKeyState.option) ? .on : .off
            hotKeySubmenu.addItem(item)
        }
        hotKeySubmenuItem.submenu = hotKeySubmenu
        menu.addItem(hotKeySubmenuItem)

        // Launch at Login toggle
        let loginItem = NSMenuItem(
            title: "Launch at Login",
            action: #selector(handleToggleLoginItem),
            keyEquivalent: ""
        )
        loginItem.target = self
        loginItem.state = LoginItemManager.isEnabled ? .on : .off
        menu.addItem(loginItem)

        // Reindex Applications
        let count = appCountProvider()
        let reindexTitle = count > 0 ? "Reindex Applications (\(count))" : "Reindex Applications"
        let reindexItem = NSMenuItem(
            title: reindexTitle,
            action: #selector(handleReindex),
            keyEquivalent: ""
        )
        reindexItem.target = self
        menu.addItem(reindexItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(
            title: "Quit WhereIsPP",
            action: #selector(handleQuit),
            keyEquivalent: "q"
        )
        quitItem.target = self
        menu.addItem(quitItem)
    }

    @objc private func handleOpen() {
        onOpenLauncher()
    }

    @objc private func handleOpenAISettings() {
        onOpenAISettings()
    }

    @objc private func handleOpenInMyLifeSettings() {
        onOpenInMyLifeSettings()
    }

    @objc private func handleOpenSwitcherSettings() {
        onOpenSwitcherSettings()
    }

    @objc private func handleThemeChoice(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let theme = AppTheme(rawValue: raw) else {
            return
        }
        onSelectTheme(theme)
    }

    @objc private func handleToggleMascot() {
        onToggleMascot()
    }

    @objc private func handleResetTimeoutChoice(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let option = SessionResetTimeout(rawValue: raw) else {
            return
        }
        onSelectResetTimeout(option)
    }

    @objc private func handleHotKeyChoice(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let option = HotKeyOption(rawValue: raw) else {
            return
        }
        onSelectHotKey(option)
    }

    @objc private func handleToggleLoginItem() {
        let desired = !LoginItemManager.isEnabled
        do {
            try LoginItemManager.setEnabled(desired)
        } catch {
            let alert = NSAlert()
            alert.alertStyle = .warning
            alert.messageText = "Could not update Launch at Login"
            alert.informativeText = "Install \"WhereIsPP.app\" into /Applications and try again.\n\nDetails: \(error.localizedDescription)"
            alert.runModal()
        }
    }

    @objc private func handleReindex() {
        onReindex()
    }

    @objc private func handleQuit() {
        onQuit()
    }
}
