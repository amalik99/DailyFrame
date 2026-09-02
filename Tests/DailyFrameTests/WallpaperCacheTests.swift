import XCTest
@testable import DailyFrame

final class WallpaperCacheTests: XCTestCase {
    func testPruneRemovesOldestFilesToMeetCountLimit() throws {
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let files = try makeFiles(in: directory, sizes: [1, 1, 1, 1])

        try WallpaperCache.prune(
            directory: directory,
            maximumFileCount: 2,
            maximumByteCount: .max
        )

        XCTAssertFalse(FileManager.default.fileExists(atPath: files[0].path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: files[1].path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: files[2].path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: files[3].path))
    }

    func testPruneMeetsByteLimitWithoutRemovingProtectedFile() throws {
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let files = try makeFiles(in: directory, sizes: [4, 4, 4])

        try WallpaperCache.prune(
            directory: directory,
            protecting: [files[0]],
            maximumFileCount: .max,
            maximumByteCount: 8
        )

        XCTAssertTrue(FileManager.default.fileExists(atPath: files[0].path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: files[1].path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: files[2].path))
    }

    private func makeTemporaryDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("WallpaperCacheTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(
            at: directory,
            withIntermediateDirectories: true
        )
        return directory
    }

    private func makeFiles(in directory: URL, sizes: [Int]) throws -> [URL] {
        try sizes.enumerated().map { index, size in
            let url = directory.appendingPathComponent("\(index).jpg")
            try Data(repeating: UInt8(index), count: size).write(to: url)
            try FileManager.default.setAttributes(
                [.modificationDate: Date(timeIntervalSince1970: TimeInterval(index))],
                ofItemAtPath: url.path
            )
            return url
        }
    }
}
