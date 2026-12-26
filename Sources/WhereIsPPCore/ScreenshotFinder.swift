import Foundation
import UniformTypeIdentifiers

public struct ScreenshotItem: Identifiable, Hashable, Sendable {
    public let url: URL
    public let takenAt: Date
    public var id: String { url.path }

    public init(url: URL, takenAt: Date) {
        self.url = url
        self.takenAt = takenAt
    }
}

/// Finds the newest screenshots in the folder where macOS saves them. It only reads.
public struct ScreenshotFinder: Sendable {
    public enum Result: Equatable, Sendable {
        case found([ScreenshotItem])
        case accessDenied(folder: URL)
        case failed(folder: URL)
    }

    public let folder: URL
    public let limit: Int

    public init(folder: URL = ScreenshotFinder.systemFolder(), limit: Int = 12) {
        self.folder = folder
        self.limit = limit
    }

    /// The folder from the macOS screenshot setting, or the Desktop, which macOS uses by default.
    public static func systemFolder(
        setting: String? = UserDefaults(suiteName: "com.apple.screencapture")?.string(forKey: "location"),
        home: URL = FileManager.default.homeDirectoryForCurrentUser
    ) -> URL {
        let desktop = home.appendingPathComponent("Desktop", isDirectory: true)
        guard var path = setting?.trimmingCharacters(in: .whitespaces), !path.isEmpty else { return desktop }
        if path.hasPrefix("file://"), let url = URL(string: path) { path = url.path }
        if path == "~" || path.hasPrefix("~/") { path = home.path + path.dropFirst() }
        return path.hasPrefix("/") ? URL(fileURLWithPath: path, isDirectory: true) : desktop
    }

    public func find() -> Result {
        let keys: Set<URLResourceKey> = [.creationDateKey, .contentTypeKey, .isRegularFileKey]
        let files: [URL]
        do {
            files = try FileManager.default.contentsOfDirectory(
                at: folder, includingPropertiesForKeys: Array(keys), options: .skipsHiddenFiles
            )
        } catch {
            return Self.isPermissionError(error) ? .accessDenied(folder: folder) : .failed(folder: folder)
        }

        let images = files.compactMap { url -> ScreenshotItem? in
            guard let values = try? url.resourceValues(forKeys: keys),
                  values.isRegularFile == true,
                  values.contentType?.conforms(to: .image) == true,
                  let created = values.creationDate else { return nil }
            return ScreenshotItem(url: url, takenAt: created)
        }
        // Newest first, and stop reading marks as soon as there are enough.
        let newest = images.sorted { $0.takenAt > $1.takenAt }.lazy.filter { Self.isScreenshot($0.url) }.prefix(limit)
        return .found(Array(newest))
    }

    /// Returns only the newest screenshot, stopping as soon as one is found.
    public func findLatest() -> ScreenshotItem? {
        let single = limit == 1 ? self : ScreenshotFinder(folder: folder, limit: 1)
        guard case .found(let items) = single.find() else { return nil }
        return items.first
    }

    /// macOS marks its screenshots with this attribute in every language.
    /// The English names are a fallback for files that lost the mark, for example in a sync service.
    static func isScreenshot(_ url: URL) -> Bool {
        if getxattr(url.path, "com.apple.metadata:kMDItemIsScreenCapture", nil, 0, 0, 0) > 0 { return true }
        let name = url.lastPathComponent
        return name.hasPrefix("Screenshot ") || name.hasPrefix("Screen Shot ")
    }

    private static func isPermissionError(_ error: Error) -> Bool {
        let error = error as NSError
        if error.domain == NSCocoaErrorDomain && error.code == NSFileReadNoPermissionError { return true }
        let cause = error.userInfo[NSUnderlyingErrorKey] as? NSError
        return cause?.domain == NSPOSIXErrorDomain && [Int(EPERM), Int(EACCES)].contains(cause?.code ?? 0)
    }
}
