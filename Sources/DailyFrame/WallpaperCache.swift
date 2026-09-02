import Foundation

/// Event-driven maintenance for Daily Frame's internal wallpaper cache.
/// User-requested copies in Pictures are outside this directory and scope.
enum WallpaperCache {
    static let maximumFileCount = 100
    static let maximumByteCount: Int64 = 1_073_741_824 // 1 GiB
    private static let maintenanceQueue = DispatchQueue(
        label: "ai.cloudlabs.dailyframe.wallpaper-cache",
        qos: .utility
    )

    private struct Entry {
        let url: URL
        let byteCount: Int64
        let modificationDate: Date
    }

    /// Marks the applied file as recently used, then removes the oldest cache
    /// entries until both limits are satisfied. Cleanup failures never make an
    /// otherwise successful wallpaper change fail.
    static func scheduleRecordUse(
        of fileURL: URL,
        protecting protectedURLs: [URL] = []
    ) {
        maintenanceQueue.async {
            recordUse(of: fileURL, protecting: protectedURLs)
        }
    }

    static func recordUse(
        of fileURL: URL,
        protecting protectedURLs: [URL] = [],
        fileManager: FileManager = .default,
        now: Date = Date()
    ) {
        try? fileManager.setAttributes(
            [.modificationDate: now],
            ofItemAtPath: fileURL.path
        )
        try? prune(
            directory: fileURL.deletingLastPathComponent(),
            protecting: protectedURLs + [fileURL],
            fileManager: fileManager
        )
    }

    static func prune(
        directory: URL,
        protecting protectedURLs: [URL] = [],
        maximumFileCount: Int = WallpaperCache.maximumFileCount,
        maximumByteCount: Int64 = WallpaperCache.maximumByteCount,
        fileManager: FileManager = .default
    ) throws {
        let keys: Set<URLResourceKey> = [
            .isRegularFileKey,
            .fileSizeKey,
            .contentModificationDateKey,
        ]
        let urls = try fileManager.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: Array(keys),
            options: [.skipsHiddenFiles]
        )
        let entries = urls.compactMap { url -> Entry? in
            guard let values = try? url.resourceValues(forKeys: keys),
                  values.isRegularFile == true else { return nil }
            return Entry(
                url: url,
                byteCount: Int64(values.fileSize ?? 0),
                modificationDate: values.contentModificationDate ?? .distantPast
            )
        }
        .sorted { lhs, rhs in
            if lhs.modificationDate == rhs.modificationDate {
                return lhs.url.lastPathComponent < rhs.url.lastPathComponent
            }
            return lhs.modificationDate < rhs.modificationDate
        }

        var remainingCount = entries.count
        var remainingBytes = entries.reduce(Int64(0)) { $0 + $1.byteCount }
        let protectedPaths = Set(protectedURLs.map { $0.standardizedFileURL.path })

        for entry in entries {
            guard remainingCount > maximumFileCount || remainingBytes > maximumByteCount else {
                break
            }
            guard !protectedPaths.contains(entry.url.standardizedFileURL.path) else { continue }

            do {
                try fileManager.removeItem(at: entry.url)
                remainingCount -= 1
                remainingBytes -= entry.byteCount
            } catch {
                // Continue trying other old entries; cache cleanup is best effort.
                continue
            }
        }
    }
}
