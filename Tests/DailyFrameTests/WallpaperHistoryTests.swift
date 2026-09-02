import XCTest
@testable import DailyFrame

final class WallpaperHistoryTests: XCTestCase {
    func testRecordContainsOnlyAppliedItemsInDisplayOrder() {
        var items = [makeItem(0), makeItem(1)]
        var selectedIndex = 1

        WallpaperHistory.record(
            makeItem(2),
            in: &items,
            selectedIndex: &selectedIndex
        )

        XCTAssertEqual(items.map(\.id), ["2", "0", "1"])
        XCTAssertEqual(selectedIndex, 0)
    }

    func testRecordMovesKnownItemInsteadOfDuplicatingIt() {
        var items = [makeItem(0), makeItem(1), makeItem(2)]
        var selectedIndex = 0

        WallpaperHistory.record(
            makeItem(1),
            in: &items,
            selectedIndex: &selectedIndex
        )

        XCTAssertEqual(items.map(\.id), ["1", "0", "2"])
        XCTAssertEqual(selectedIndex, 0)
    }

    func testRecordDropsOldestDisplayedItemAtLimit() {
        var items = makeItems(count: 4)
        var selectedIndex = 0

        WallpaperHistory.record(
            makeItem(4),
            in: &items,
            selectedIndex: &selectedIndex,
            maximumItemCount: 4
        )

        XCTAssertEqual(items.map(\.id), ["4", "0", "1", "2"])
        XCTAssertEqual(selectedIndex, 0)
    }

    func testSnapshotPersistsSelectedWallpaperAcrossRelaunch() {
        let suiteName = "WallpaperHistoryTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let items = [makeItem(0), makeItem(1), makeItem(2)]

        WallpaperHistory.save(items, selectedIndex: 1, to: defaults)
        let restored = WallpaperHistory.load(from: defaults)

        XCTAssertEqual(restored.items, items)
        XCTAssertEqual(restored.selectedIndex, 1)
    }

    func testTrimmingAtStartKeepsSelectedAndNewestEntries() {
        var items = makeItems(count: 6)
        var selectedIndex = 0

        WallpaperHistory.trim(
            &items,
            keepingSelectedIndex: &selectedIndex,
            maximumItemCount: 4
        )

        XCTAssertEqual(items.map(\.id), ["0", "1", "2", "3"])
        XCTAssertEqual(selectedIndex, 0)
    }

    func testTrimmingAfterAppendPreservesSelectionAndNewEntries() {
        var items = makeItems(count: 6)
        var selectedIndex = 3

        WallpaperHistory.trim(
            &items,
            keepingSelectedIndex: &selectedIndex,
            maximumItemCount: 4
        )

        XCTAssertEqual(items.map(\.id), ["2", "3", "4", "5"])
        XCTAssertEqual(selectedIndex, 1)
        XCTAssertEqual(items[selectedIndex].id, "3")
    }

    private func makeItems(count: Int) -> [WallpaperItem] {
        (0..<count).map(makeItem)
    }

    private func makeItem(_ value: Int) -> WallpaperItem {
        WallpaperItem(
            id: String(value),
            imageURL: URL(string: "https://example.com/\(value).jpg")!,
            title: "",
            credit: "",
            creditURL: nil,
            sourceName: "Test"
        )
    }
}
