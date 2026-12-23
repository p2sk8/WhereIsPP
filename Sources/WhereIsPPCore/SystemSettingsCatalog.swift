import Foundation

public struct SettingsPaneItem: Identifiable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let subtitle: String
    public let symbolName: String
    public let urlString: String
    public let keywords: [String]

    public init(
        id: String,
        title: String,
        subtitle: String,
        symbolName: String,
        urlString: String,
        keywords: [String]
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.symbolName = symbolName
        self.urlString = urlString
        self.keywords = keywords
    }

    public var url: URL? {
        URL(string: urlString)
    }
}

public enum SystemSettingsCatalog: Sendable {
    private static let fillerWords: Set<String> = [
        "change", "set", "adjust", "open", "show", "configure", "edit",
        "settings", "setting", "system", "preferences", "preference", "pref",
        "turn", "toggle", "my", "the", "to", "for", "of", "in", "on", "off", "how"
    ]

    public static let allPanes: [SettingsPaneItem] = [
        SettingsPaneItem(
            id: "displays",
            title: "Displays",
            subtitle: "Brightness, Resolution, Night Shift, True Tone",
            symbolName: "sun.max.fill",
            urlString: "x-apple.systempreferences:com.apple.Displays-Settings.extension",
            keywords: [
                "brightness", "dim", "screen brightness", "display", "displays",
                "monitor", "screen", "resolution", "refresh rate", "hz", "promotion",
                "true tone", "night shift", "color profile", "hdr", "scale",
                "mirror", "arrange", "external monitor", "sidecar"
            ]
        ),
        SettingsPaneItem(
            id: "sound",
            title: "Sound",
            subtitle: "Volume, Output, Microphone, Alert Sounds",
            symbolName: "speaker.wave.3.fill",
            urlString: "x-apple.systempreferences:com.apple.Sound-Settings.extension",
            keywords: [
                "sound", "volume", "audio", "speaker", "speakers", "microphone",
                "mic", "input", "output", "mute", "alert", "headphones", "airpods", "balance"
            ]
        ),
        SettingsPaneItem(
            id: "wifi",
            title: "Wi-Fi",
            subtitle: "Wireless Networks, Hotspot",
            symbolName: "wifi",
            urlString: "x-apple.systempreferences:com.apple.wifi-settings-extension",
            keywords: [
                "wifi", "wi-fi", "wireless", "internet", "hotspot", "ssid", "router"
            ]
        ),
        SettingsPaneItem(
            id: "bluetooth",
            title: "Bluetooth",
            subtitle: "Pair Headphones, Keyboards, Mice",
            symbolName: "dot.radiowaves.left.and.right",
            urlString: "x-apple.systempreferences:com.apple.BluetoothSettings",
            keywords: [
                "bluetooth", "pair", "airpods", "headphones", "wireless devices", "connect"
            ]
        ),
        SettingsPaneItem(
            id: "network",
            title: "Network",
            subtitle: "Ethernet, DNS, Proxy, Firewall",
            symbolName: "network",
            urlString: "x-apple.systempreferences:com.apple.Network-Settings.extension",
            keywords: [
                "network", "ethernet", "dns", "proxy", "ip address", "firewall", "lan", "internet"
            ]
        ),
        SettingsPaneItem(
            id: "vpn",
            title: "VPN",
            subtitle: "VPN Configurations & Tunnels",
            symbolName: "lock.shield.fill",
            urlString: "x-apple.systempreferences:com.apple.NetworkExtensionSettingsUI.NESettingsUIExtension",
            keywords: [
                "vpn", "wireguard", "tunnel", "private network"
            ]
        ),
        SettingsPaneItem(
            id: "appearance",
            title: "Appearance",
            subtitle: "Dark Mode, Light Mode, Accent Color",
            symbolName: "circle.lefthalf.filled",
            urlString: "x-apple.systempreferences:com.apple.Appearance-Settings.extension",
            keywords: [
                "appearance", "dark mode", "light mode", "theme", "accent color",
                "highlight color", "sidebar icon", "scroll bars", "tint"
            ]
        ),
        SettingsPaneItem(
            id: "wallpaper",
            title: "Wallpaper",
            subtitle: "Desktop Background & Screen Saver",
            symbolName: "photo.fill",
            urlString: "x-apple.systempreferences:com.apple.Wallpaper-Settings.extension",
            keywords: [
                "wallpaper", "background", "desktop picture", "screen saver", "screensaver", "photo"
            ]
        ),
        SettingsPaneItem(
            id: "desktop-dock",
            title: "Desktop & Dock",
            subtitle: "Dock, Stage Manager, Hot Corners, Mission Control",
            symbolName: "dock.rectangle",
            urlString: "x-apple.systempreferences:com.apple.Desktop-Settings.extension",
            keywords: [
                "dock", "desktop", "stage manager", "mission control", "hot corners",
                "widgets", "auto hide", "magnification", "window tiling", "spaces", "default browser"
            ]
        ),
        SettingsPaneItem(
            id: "battery",
            title: "Battery",
            subtitle: "Low Power Mode, Battery Health, Charging",
            symbolName: "battery.75percent",
            urlString: "x-apple.systempreferences:com.apple.Battery-Settings.extension",
            keywords: [
                "battery", "power", "energy", "low power mode", "charging",
                "battery health", "optimized charging", "sleep"
            ]
        ),
        SettingsPaneItem(
            id: "keyboard",
            title: "Keyboard",
            subtitle: "Shortcuts, Key Repeat, Input Sources, Backlight",
            symbolName: "keyboard.fill",
            urlString: "x-apple.systempreferences:com.apple.Keyboard-Settings.extension",
            keywords: [
                "keyboard", "shortcuts", "keyboard shortcuts", "key repeat",
                "caps lock", "modifier keys", "input sources", "dictation",
                "text replacement", "fn key", "globe key", "keyboard brightness", "backlight"
            ]
        ),
        SettingsPaneItem(
            id: "trackpad",
            title: "Trackpad",
            subtitle: "Tap to Click, Natural Scrolling, Gestures",
            symbolName: "hand.point.up.left.fill",
            urlString: "x-apple.systempreferences:com.apple.Trackpad-Settings.extension",
            keywords: [
                "trackpad", "touchpad", "gestures", "tap to click", "scroll",
                "natural scrolling", "three finger", "force click", "swipe", "tracking speed"
            ]
        ),
        SettingsPaneItem(
            id: "mouse",
            title: "Mouse",
            subtitle: "Tracking Speed, Scrolling, Secondary Click",
            symbolName: "computermouse.fill",
            urlString: "x-apple.systempreferences:com.apple.Mouse-Settings.extension",
            keywords: [
                "mouse", "pointer", "tracking speed", "scroll direction", "right click", "secondary click"
            ]
        ),
        SettingsPaneItem(
            id: "privacy-security",
            title: "Privacy & Security",
            subtitle: "App Permissions, Camera, FileVault, Accessibility",
            symbolName: "hand.raised.fill",
            urlString: "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension",
            keywords: [
                "privacy", "security", "permissions", "camera", "screen recording",
                "full disk access", "filevault", "gatekeeper", "location services",
                "input monitoring", "automation", "lockdown"
            ]
        ),
        SettingsPaneItem(
            id: "lock-screen",
            title: "Lock Screen",
            subtitle: "Display Sleep Timer, Require Password, Screen Saver",
            symbolName: "lock.fill",
            urlString: "x-apple.systempreferences:com.apple.Lock-Screen-Settings.extension",
            keywords: [
                "lock screen", "auto lock", "turn display off", "display sleep",
                "require password", "timeout", "screen saver"
            ]
        ),
        SettingsPaneItem(
            id: "touch-id",
            title: "Touch ID & Password",
            subtitle: "Fingerprints, Login Password, Apple Watch Unlock",
            symbolName: "touchid",
            urlString: "x-apple.systempreferences:com.apple.Touch-ID-Settings.extension",
            keywords: [
                "touch id", "fingerprint", "login password", "password", "apple watch unlock"
            ]
        ),
        SettingsPaneItem(
            id: "notifications",
            title: "Notifications",
            subtitle: "App Alerts, Banners, Badges",
            symbolName: "bell.badge.fill",
            urlString: "x-apple.systempreferences:com.apple.Notifications-Settings.extension",
            keywords: [
                "notifications", "notification", "alerts", "banners", "badges"
            ]
        ),
        SettingsPaneItem(
            id: "focus",
            title: "Focus",
            subtitle: "Do Not Disturb, Work, Sleep Focus",
            symbolName: "moon.fill",
            urlString: "x-apple.systempreferences:com.apple.Focus-Settings.extension",
            keywords: [
                "focus", "do not disturb", "dnd", "silence", "sleep focus"
            ]
        ),
        SettingsPaneItem(
            id: "control-center",
            title: "Control Center",
            subtitle: "Menu Bar Icons, Clock, Battery Percentage",
            symbolName: "switch.2",
            urlString: "x-apple.systempreferences:com.apple.ControlCenter-Settings.extension",
            keywords: [
                "control center", "menu bar", "battery percentage", "clock options",
                "automatically hide menu bar", "now playing"
            ]
        ),
        SettingsPaneItem(
            id: "spotlight",
            title: "Spotlight",
            subtitle: "Search Results, Privacy, Indexing",
            symbolName: "magnifyingglass.circle.fill",
            urlString: "x-apple.systempreferences:com.apple.Spotlight-Settings.extension",
            keywords: [
                "spotlight", "search indexing", "siri suggestions"
            ]
        ),
        SettingsPaneItem(
            id: "accessibility",
            title: "Accessibility",
            subtitle: "Zoom, Display Contrast, Reduce Motion, Cursor Size",
            symbolName: "accessibility",
            urlString: "x-apple.systempreferences:com.apple.Accessibility-Settings.extension",
            keywords: [
                "accessibility", "zoom", "voiceover", "contrast", "reduce motion",
                "reduce transparency", "cursor size", "pointer size", "captions", "color filters", "invert"
            ]
        ),
        SettingsPaneItem(
            id: "general",
            title: "General",
            subtitle: "About, Software Update, Storage, Login Items",
            symbolName: "gearshape.fill",
            urlString: "x-apple.systempreferences:com.apple.systempreferences.GeneralSettings",
            keywords: [
                "general", "system settings"
            ]
        ),
        SettingsPaneItem(
            id: "about",
            title: "About This Mac",
            subtitle: "Chip, Memory, Serial Number, macOS Version",
            symbolName: "laptopcomputer",
            urlString: "x-apple.systempreferences:com.apple.SystemProfiler.AboutExtension",
            keywords: [
                "about", "about this mac", "specs", "serial number", "chip",
                "memory", "ram", "macos version", "model", "computer name"
            ]
        ),
        SettingsPaneItem(
            id: "software-update",
            title: "Software Update",
            subtitle: "Check for macOS Updates & Beta Releases",
            symbolName: "arrow.down.circle.fill",
            urlString: "x-apple.systempreferences:com.apple.Software-Update-Settings.extension",
            keywords: [
                "software update", "update", "upgrade", "macos update", "beta"
            ]
        ),
        SettingsPaneItem(
            id: "storage",
            title: "Storage",
            subtitle: "Disk Usage, Free Space, Cleanup",
            symbolName: "internaldrive.fill",
            urlString: "x-apple.systempreferences:com.apple.settings.Storage",
            keywords: [
                "storage", "disk", "disk space", "free space", "ssd", "cleanup", "capacity"
            ]
        ),
        SettingsPaneItem(
            id: "login-items",
            title: "Login Items & Extensions",
            subtitle: "Open at Login Apps & Background Processes",
            symbolName: "power.circle.fill",
            urlString: "x-apple.systempreferences:com.apple.LoginItems-Settings.extension",
            keywords: [
                "login items", "startup", "launch at login", "open at login",
                "background items", "autostart", "extensions"
            ]
        ),
        SettingsPaneItem(
            id: "airdrop-handoff",
            title: "AirDrop & Handoff",
            subtitle: "AirDrop, Continuity, Universal Clipboard, AirPlay",
            symbolName: "airplayaudio",
            urlString: "x-apple.systempreferences:com.apple.AirDrop-Handoff-Settings.extension",
            keywords: [
                "airdrop", "handoff", "universal clipboard", "continuity",
                "airplay", "iphone mirroring"
            ]
        ),
        SettingsPaneItem(
            id: "date-time",
            title: "Date & Time",
            subtitle: "Time Zone, Automatic Clock, 24-Hour Format",
            symbolName: "clock.fill",
            urlString: "x-apple.systempreferences:com.apple.Date-Time-Settings.extension",
            keywords: [
                "date", "time", "timezone", "time zone", "24-hour", "clock"
            ]
        ),
        SettingsPaneItem(
            id: "language-region",
            title: "Language & Region",
            subtitle: "Preferred Languages, Temperature Units, Formats",
            symbolName: "globe",
            urlString: "x-apple.systempreferences:com.apple.Localization-Settings.extension",
            keywords: [
                "language", "region", "locale", "celsius", "fahrenheit",
                "temperature", "currency", "measurement"
            ]
        ),
        SettingsPaneItem(
            id: "sharing",
            title: "Sharing",
            subtitle: "Remote Login (SSH), Screen & File Sharing",
            symbolName: "person.2.wave.2.fill",
            urlString: "x-apple.systempreferences:com.apple.Sharing-Settings.extension",
            keywords: [
                "sharing", "ssh", "remote login", "screen sharing", "file sharing", "hostname"
            ]
        ),
        SettingsPaneItem(
            id: "time-machine",
            title: "Time Machine",
            subtitle: "Backups & Backup Disks",
            symbolName: "clock.arrow.circlepath",
            urlString: "x-apple.systempreferences:com.apple.Time-Machine-Settings.extension",
            keywords: [
                "time machine", "backup", "backups", "restore"
            ]
        ),
        SettingsPaneItem(
            id: "users-groups",
            title: "Users & Groups",
            subtitle: "User Accounts, Admin, Guest User",
            symbolName: "person.2.fill",
            urlString: "x-apple.systempreferences:com.apple.Users-Groups-Settings.extension",
            keywords: [
                "users", "groups", "user account", "guest user", "admin"
            ]
        ),
        SettingsPaneItem(
            id: "printers-scanners",
            title: "Printers & Scanners",
            subtitle: "Add Printers, Print Queue, Scanners",
            symbolName: "printer.fill",
            urlString: "x-apple.systempreferences:com.apple.Print-Scan-Settings.extension",
            keywords: [
                "printer", "printers", "scanner", "scanners", "print"
            ]
        ),
        SettingsPaneItem(
            id: "apple-account",
            title: "Apple Account",
            subtitle: "iCloud, Find My, Media & Purchases",
            symbolName: "person.crop.circle.fill",
            urlString: "x-apple.systempreferences:com.apple.systempreferences.AppleIDSettings",
            keywords: [
                "apple id", "apple account", "icloud", "find my", "subscriptions"
            ]
        ),
        SettingsPaneItem(
            id: "siri",
            title: "Apple Intelligence & Siri",
            subtitle: "Siri Voice, Shortcuts, Apple Intelligence",
            symbolName: "waveform.circle.fill",
            urlString: "x-apple.systempreferences:com.apple.Siri-Settings.extension",
            keywords: [
                "siri", "apple intelligence", "voice assistant"
            ]
        ),
        SettingsPaneItem(
            id: "screen-time",
            title: "Screen Time",
            subtitle: "App Usage, Downtime, Limits",
            symbolName: "hourglass",
            urlString: "x-apple.systempreferences:com.apple.Screen-Time-Settings.extension",
            keywords: [
                "screen time", "downtime", "app limits", "usage stats"
            ]
        ),
        SettingsPaneItem(
            id: "internet-accounts",
            title: "Internet Accounts",
            subtitle: "Google, iCloud, Mail & Calendar Accounts",
            symbolName: "at.circle.fill",
            urlString: "x-apple.systempreferences:com.apple.Internet-Accounts-Settings.extension",
            keywords: [
                "internet accounts", "mail accounts", "email account", "google account", "exchange"
            ]
        ),
        SettingsPaneItem(
            id: "wallet",
            title: "Wallet & Apple Pay",
            subtitle: "Cards & Apple Pay",
            symbolName: "creditcard.fill",
            urlString: "x-apple.systempreferences:com.apple.WalletSettingsExtension",
            keywords: [
                "wallet", "apple pay", "credit card", "cards"
            ]
        )
    ]

    /// Scores how strongly `query` matches a System Settings pane across title and keywords,
    /// supporting natural multi-word phrases like "change brightness" or "keyboard shortcuts".
    public static func match(query: String, pane: SettingsPaneItem) -> Int? {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else { return nil }

        let cleaned = normalizedQuery(trimmed)
        let effectiveQuery = cleaned.isEmpty ? trimmed : cleaned

        var bestScore: Int?

        // 1. Direct match on title
        if let titleScore = FuzzyMatcher.match(query: effectiveQuery, target: pane.title) {
            // Require reasonably strong title match (prefix/substring or tight fuzzy)
            if titleScore >= 1_800 {
                bestScore = max(bestScore ?? 0, titleScore)
            }
        }

        // 2. Direct match on keywords (exact/prefix/substring only to prevent noisy false positives)
        let qLower = effectiveQuery.lowercased()
        for keyword in pane.keywords {
            let kLower = keyword.lowercased()
            if kLower == qLower {
                bestScore = max(bestScore ?? 0, 9_200)
            } else if kLower.hasPrefix(qLower) && qLower.count >= 3 {
                let penalty = min(400, (kLower.count - qLower.count) * 8)
                bestScore = max(bestScore ?? 0, 5_800 - penalty)
            } else if kLower.contains(qLower) && qLower.count >= 4 {
                bestScore = max(bestScore ?? 0, 3_600)
            } else if qLower.contains(kLower) && kLower.count >= 4 {
                bestScore = max(bestScore ?? 0, 4_200)
            }
        }

        // 3. Multi-word token matching (e.g. "screen brightness", "dark mode", "menu bar clock")
        let tokens = effectiveQuery
            .lowercased()
            .split(whereSeparator: { $0.isWhitespace })
            .map(String.init)

        if tokens.count >= 2 {
            let searchable = ([pane.title] + pane.keywords).map { $0.lowercased() }
            var matchedTokens = 0
            var tokenScoreSum = 0

            for token in tokens where token.count >= 2 {
                if searchable.contains(where: { $0 == token || $0.split(separator: " ").contains(Substring(token)) }) {
                    matchedTokens += 1
                    tokenScoreSum += 2_600
                } else if searchable.contains(where: { $0.hasPrefix(token) || $0.contains(" \(token)") }) {
                    matchedTokens += 1
                    tokenScoreSum += 1_900
                }
            }

            if matchedTokens == tokens.count {
                let multiScore = min(9_400, 3_200 + tokenScoreSum)
                bestScore = max(bestScore ?? 0, multiScore)
            }
        }

        return bestScore
    }

    private static func normalizedQuery(_ query: String) -> String {
        let tokens = query
            .lowercased()
            .split(whereSeparator: { $0.isWhitespace })
            .map(String.init)
        guard tokens.count > 1 else { return query }

        let meaningful = tokens.filter { !fillerWords.contains($0) }
        return meaningful.isEmpty ? query : meaningful.joined(separator: " ")
    }
}
