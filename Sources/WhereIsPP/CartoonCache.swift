import AppKit
import WhereIsPPCore

@MainActor
final class CartoonCache {
    static let shared = CartoonCache()

    private let cache = NSCache<NSString, NSImage>()
    private var missingKeys = Set<String>()

    private init() {
        cache.countLimit = 128
    }

    func image(for word: String) -> NSImage? {
        guard let key = CartoonIllustration.normalizedWord(word) else { return nil }
        let nsKey = key as NSString

        if let cached = cache.object(forKey: nsKey) {
            return cached
        }
        if missingKeys.contains(key) {
            return nil
        }

        guard let url = CartoonIllustration.url(for: key),
              let image = NSImage(contentsOf: url) else {
            missingKeys.insert(key)
            return nil
        }

        cache.setObject(image, forKey: nsKey)
        return image
    }
}
