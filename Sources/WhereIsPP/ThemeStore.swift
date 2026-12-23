import Foundation
import Observation
import WhereIsPPCore

@MainActor
@Observable
final class ThemeStore {
    private static let defaultsKey = "com.personal.whereispp.theme.v1"

    var selectedTheme: AppTheme {
        didSet {
            UserDefaults.standard.set(selectedTheme.rawValue, forKey: Self.defaultsKey)
        }
    }

    init() {
        let saved = UserDefaults.standard.string(forKey: Self.defaultsKey)
        self.selectedTheme = saved.flatMap(AppTheme.init(rawValue:)) ?? .nativeGlass
    }

    var palette: ThemePalette {
        ThemePalette.palette(for: selectedTheme)
    }
}
