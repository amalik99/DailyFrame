import AppKit

/// Downloads images and sets them as the macOS desktop picture.
struct WallpaperManager {
    private let session: URLSession

    init(session: URLSession = .shared) {
        self.session = session
    }

    /// `~/Library/Application Support/DailyFrame` — where the current wallpaper
    /// file is cached so the OS has a stable on-disk URL to point at.
    static var supportDirectory: URL {
        FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("DailyFrame", isDirectory: true)
    }

    /// `~/Pictures/Daily Frame` — where images are copied when the user opts in.
    static var savedPicturesDirectory: URL {
        FileManager.default
            .urls(for: .picturesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Daily Frame", isDirectory: true)
    }

    static func cachedFileURL(for item: WallpaperItem) -> URL {
        supportDirectory.appendingPathComponent(safeFileName(for: item))
    }

    /// Downloads `item`, applies it to the requested screens, optionally saves a
    /// copy to `~/Pictures/Daily Frame`, and returns the local file URL.
    @discardableResult
    @MainActor
    func apply(_ item: WallpaperItem, allDisplays: Bool, saveCopy: Bool) async throws -> URL {
        let fileURL = try await download(item)

        let screens = allDisplays ? NSScreen.screens : [NSScreen.main].compactMap { $0 }
        for screen in screens {
            try NSWorkspace.shared.setDesktopImageURL(fileURL, for: screen, options: [:])
        }

        // Cache maintenance is queued only after an image is used. It has no
        // timer or polling, stays off the main actor, and never touches saved
        // Pictures copies.
        let displayedWallpaperURLs = NSScreen.screens.compactMap {
            NSWorkspace.shared.desktopImageURL(for: $0)
        }
        WallpaperCache.scheduleRecordUse(
            of: fileURL,
            protecting: displayedWallpaperURLs
        )

        if saveCopy {
            try? copyToPictures(fileURL)
        }
        return fileURL
    }

    private func download(_ item: WallpaperItem) async throws -> URL {
        let (data, response) = try await session.data(from: item.imageURL)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw WallpaperSourceError.badResponse
        }

        let directory = Self.supportDirectory
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        // A stable, item-specific filename ensures the OS reloads the picture
        // (it caches by URL) while reusing the same file for the same image.
        let fileURL = Self.cachedFileURL(for: item)
        try data.write(to: fileURL, options: .atomic)
        return fileURL
    }

    /// A filesystem-safe filename derived from the item id. Source ids can
    /// contain slashes and colons (e.g. an Unsplash photo URL), which would
    /// otherwise be interpreted as missing subdirectories.
    private static func safeFileName(for item: WallpaperItem) -> String {
        let ext = item.imageURL.pathExtension.isEmpty ? "jpg" : item.imageURL.pathExtension
        let base = item.id.replacingOccurrences(
            of: "[^A-Za-z0-9._-]", with: "-", options: .regularExpression)
        return "\(base.prefix(120)).\(ext)"
    }

    private func copyToPictures(_ fileURL: URL) throws {
        let directory = Self.savedPicturesDirectory
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let destination = directory.appendingPathComponent(fileURL.lastPathComponent)
        if !FileManager.default.fileExists(atPath: destination.path) {
            try FileManager.default.copyItem(at: fileURL, to: destination)
        }
    }
}
