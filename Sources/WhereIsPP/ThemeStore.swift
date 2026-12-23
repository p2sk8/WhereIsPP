import Foundation
import Observation
import WhereIsPPCore

@MainActor
@Observable
final class ThemeStore {
    private static let defaultsKey = "com.personal.whereispp.theme.v1"
    private static let mascotEnabledKey = "com.personal.whereispp.mascotEnabled.v1"
    private static let resetTimeoutKey = "com.personal.whereispp.resetTimeout.v1"

    var selectedTheme: AppTheme {
        didSet {
            UserDefaults.standard.set(selectedTheme.rawValue, forKey: Self.defaultsKey)
        }
    }

    var showMascot: Bool {
        didSet {
            UserDefaults.standard.set(showMascot, forKey: Self.mascotEnabledKey)
        }
    }

    var sessionResetTimeout: SessionResetTimeout {
        didSet {
            UserDefaults.standard.set(sessionResetTimeout.rawValue, forKey: Self.resetTimeoutKey)
        }
    }

    init() {
        let saved = UserDefaults.standard.string(forKey: Self.defaultsKey)
        self.selectedTheme = saved.flatMap(AppTheme.init(rawValue:)) ?? .p2sk8Cobalt

        if UserDefaults.standard.object(forKey: Self.mascotEnabledKey) == nil {
            self.showMascot = true
        } else {
            self.showMascot = UserDefaults.standard.bool(forKey: Self.mascotEnabledKey)
        }

        let savedTimeout = UserDefaults.standard.string(forKey: Self.resetTimeoutKey)
        self.sessionResetTimeout = savedTimeout.flatMap(SessionResetTimeout.init(rawValue:)) ?? .threeMinutes
    }

    var palette: ThemePalette {
        ThemePalette.palette(for: selectedTheme)
    }
}
