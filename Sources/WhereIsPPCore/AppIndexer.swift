import Foundation

public final class AppIndexer: Sendable {
    public static let defaultDirectories: [URL] = {
        var dirs: [URL] = [
            URL(fileURLWithPath: "/Applications", isDirectory: true),
            URL(fileURLWithPath: "/System/Applications", isDirectory: true),
            URL(fileURLWithPath: "/System/Applications/Utilities", isDirectory: true),
            FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications", isDirectory: true)
        ]
        // Deduplicate standardized paths
        var seen = Set<String>()
        dirs = dirs.filter { seen.insert($0.standardizedFileURL.path).inserted }
        return dirs
    }()

    public static let defaultExtraApps: [URL] = [
        URL(fileURLWithPath: "/System/Library/CoreServices/Finder.app", isDirectory: true)
    ]

    private let directories: [URL]
    private let extraApps: [URL]

    public init(
        directories: [URL] = AppIndexer.defaultDirectories,
        extraApps: [URL] = AppIndexer.defaultExtraApps
    ) {
        self.directories = directories
        self.extraApps = extraApps
    }

    public func scanApplications() -> [AppItem] {
        let fm = FileManager.default
        var foundByPath: [String: AppItem] = [:]

        for directory in directories {
            scanDirectory(directory, depth: 0, maxDepth: 2, fileManager: fm, into: &foundByPath)
        }

        for appURL in extraApps {
            if fm.fileExists(atPath: appURL.path), let item = makeAppItem(from: appURL, fileManager: fm) {
                foundByPath[item.path] = item
            }
        }

        return foundByPath.values.sorted {
            $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
    }

    private func scanDirectory(
        _ directory: URL,
        depth: Int,
        maxDepth: Int,
        fileManager: FileManager,
        into results: inout [String: AppItem]
    ) {
        guard depth <= maxDepth else { return }

        guard let entries = try? fileManager.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: [.isDirectoryKey, .isSymbolicLinkKey],
            options: [.skipsHiddenFiles]
        ) else {
            return
        }

        for url in entries {
            let resolved = url.resolvingSymlinksInPath()
            if url.pathExtension.lowercased() == "app" || resolved.pathExtension.lowercased() == "app" {
                let targetURL = url.pathExtension.lowercased() == "app" ? url : resolved
                if let item = makeAppItem(from: targetURL, fileManager: fileManager) {
                    results[item.path] = item
                }
                // Never descend into .app bundles
                continue
            }

            if depth < maxDepth,
               let values = try? url.resourceValues(forKeys: [.isDirectoryKey]),
               values.isDirectory == true {
                scanDirectory(url, depth: depth + 1, maxDepth: maxDepth, fileManager: fileManager, into: &results)
            }
        }
    }

    private func makeAppItem(from url: URL, fileManager: FileManager) -> AppItem? {
        let standardized = url.standardizedFileURL
        let path = standardized.path

        let infoPlistURL = standardized.appendingPathComponent("Contents/Info.plist")
        let plist = NSDictionary(contentsOf: infoPlistURL) as? [String: Any]
        let bundleId = plist?["CFBundleIdentifier"] as? String

        var displayName = fileManager.displayName(atPath: path)
        if displayName.lowercased().hasSuffix(".app") {
            displayName = String(displayName.dropLast(4))
        }

        if displayName.isEmpty {
            displayName = (plist?["CFBundleDisplayName"] as? String)
                ?? (plist?["CFBundleName"] as? String)
                ?? standardized.deletingPathExtension().lastPathComponent
        }

        guard !displayName.isEmpty else { return nil }
        return AppItem(name: displayName, bundleIdentifier: bundleId, path: path)
    }
}

public final class UsageStore: @unchecked Sendable {
    private let defaults: UserDefaults
    private let key = "com.personal.whereispp.appUsage.v1"
    private let lock = NSLock()

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func loadAll() -> [String: AppUsageRecord] {
        lock.lock()
        defer { lock.unlock() }
        guard let data = defaults.data(forKey: key),
              let decoded = try? JSONDecoder().decode([String: AppUsageRecord].self, from: data) else {
            return [:]
        }
        return decoded
    }

    @discardableResult
    public func recordLaunch(for appPath: String, at date: Date = Date()) -> [String: AppUsageRecord] {
        lock.lock()
        defer { lock.unlock() }
        var map: [String: AppUsageRecord]
        if let data = defaults.data(forKey: key),
           let decoded = try? JSONDecoder().decode([String: AppUsageRecord].self, from: data) {
            map = decoded
        } else {
            map = [:]
        }

        var record = map[appPath] ?? AppUsageRecord(launchCount: 0, lastLaunched: date)
        record.launchCount += 1
        record.lastLaunched = date
        map[appPath] = record

        if let data = try? JSONEncoder().encode(map) {
            defaults.set(data, forKey: key)
        }
        return map
    }
}

public final class DirectoryWatcher: @unchecked Sendable {
    private var sources: [DispatchSourceFileSystemObject] = []
    private var descriptors: [Int32] = []
    private let queue = DispatchQueue(label: "com.personal.whereispp.dirwatcher", qos: .utility)
    private var debounceWorkItem: DispatchWorkItem?
    private let onChange: @Sendable () -> Void

    public init(directories: [URL], onChange: @escaping @Sendable () -> Void) {
        self.onChange = onChange
        for dir in directories {
            watch(directory: dir)
        }
    }

    private func watch(directory: URL) {
        let fd = open(directory.path, O_EVTONLY)
        guard fd >= 0 else { return }

        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd,
            eventMask: [.write, .rename, .delete, .attrib],
            queue: queue
        )

        source.setEventHandler { [weak self] in
            self?.scheduleNotification()
        }

        source.setCancelHandler {
            close(fd)
        }

        descriptors.append(fd)
        sources.append(source)
        source.resume()
    }

    private func scheduleNotification() {
        debounceWorkItem?.cancel()
        let item = DispatchWorkItem { [onChange] in
            onChange()
        }
        debounceWorkItem = item
        queue.asyncAfter(deadline: .now() + 0.8, execute: item)
    }

    deinit {
        debounceWorkItem?.cancel()
        for source in sources {
            source.cancel()
        }
    }
}
