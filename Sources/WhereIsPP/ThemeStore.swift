import Foundation
import Observation
import WhereIsPPCore

@MainActor
@Observable
final class ThemeStore {
    private static let defaultsKey = "com.personal.whereispp.theme.v1"
    private static let mascotEnabledKey = "com.personal.whereispp.mascotEnabled.v1"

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

    init() {
        let saved = UserDefaults.standard.string(forKey: Self.defaultsKey)
        self.selectedTheme = saved.flatMap(AppTheme.init(rawValue:)) ?? .p2sk8Cobalt

        if UserDefaults.standard.object(forKey: Self.mascotEnabledKey) == nil {
            self.showMascot = true
        } else {
            self.showMascot = UserDefaults.standard.bool(forKey: Self.mascotEnabledKey)
        }
    }

    var palette: ThemePalette {
        ThemePalette.palette(for: selectedTheme)
    }
}
