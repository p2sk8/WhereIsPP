import AppKit
import SwiftUI
import WhereIsPPCore

/// Small pictures for the clipboard view. They are made when a row appears and dropped when the view closes.
@MainActor
final class ThumbnailCache {
    static let shared = ThumbnailCache()

    private let cache = NSCache<NSString, NSImage>()

    private init() {
        cache.countLimit = 60
    }

    func cached(_ url: URL) -> NSImage? {
        cache.object(forKey: url.path as NSString)
    }

    func load(_ url: URL) async -> NSImage? {
        if let image = cached(url) { return image }
        let small = await Task.detached(priority: .userInitiated) { ImageFile.thumbnail(at: url, maxPixels: 320) }.value
        guard let small, !Task.isCancelled else { return nil }
        let image = NSImage(cgImage: small, size: .zero)
        cache.setObject(image, forKey: url.path as NSString)
        return image
    }

    func clear() {
        cache.removeAllObjects()
    }
}

struct ThumbnailView: View {
    let url: URL
    let contentMode: ContentMode
    @State private var image: NSImage?

    var body: some View {
        ZStack {
            Color.clear
            if let image = image ?? ThumbnailCache.shared.cached(url) {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: contentMode)
            }
        }
        .task(id: url) { image = await ThumbnailCache.shared.load(url) }
    }
}
