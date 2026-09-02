import Foundation

/// Stores only wallpapers that were successfully applied, so Previous/Next
/// reflects what the user actually saw. The snapshot survives relaunches and
/// remains bounded to avoid unbounded preferences or in-memory growth.
enum WallpaperHistory {
    static let maximumItemCount = 100
    private static let storageKey = "wallpaperHistory"

    struct Snapshot: Codable, Equatable {
        var items: [WallpaperItem]
        var selectedIndex: Int

        static let empty = Snapshot(items: [], selectedIndex: 0)
    }

    static func load(
        from defaults: UserDefaults = .standard,
        maximumItemCount: Int = WallpaperHistory.maximumItemCount
    ) -> Snapshot {
        guard let data = defaults.data(forKey: storageKey),
              var snapshot = try? PropertyListDecoder().decode(Snapshot.self, from: data),
              !snapshot.items.isEmpty else { return .empty }

        snapshot.selectedIndex = min(
            max(snapshot.selectedIndex, 0),
            snapshot.items.count - 1
        )
        trim(
            &snapshot.items,
            keepingSelectedIndex: &snapshot.selectedIndex,
            maximumItemCount: maximumItemCount
        )
        return snapshot
    }

    static func save(
        _ items: [WallpaperItem],
        selectedIndex: Int,
        to defaults: UserDefaults = .standard,
        maximumItemCount: Int = WallpaperHistory.maximumItemCount
    ) {
        guard !items.isEmpty else {
            defaults.removeObject(forKey: storageKey)
            return
        }
        var boundedItems = items
        var safeIndex = min(max(selectedIndex, 0), items.count - 1)
        trim(
            &boundedItems,
            keepingSelectedIndex: &safeIndex,
            maximumItemCount: maximumItemCount
        )
        let snapshot = Snapshot(items: boundedItems, selectedIndex: safeIndex)
        guard let data = try? PropertyListEncoder().encode(snapshot) else { return }
        defaults.set(data, forKey: storageKey)
    }

    /// Insert a newly applied wallpaper at the front. Reapplying a known item
    /// moves it forward instead of creating duplicate history entries.
    static func record(
        _ item: WallpaperItem,
        in items: inout [WallpaperItem],
        selectedIndex: inout Int,
        maximumItemCount: Int = WallpaperHistory.maximumItemCount
    ) {
        items.removeAll { $0.id == item.id }
        items.insert(item, at: 0)
        selectedIndex = 0
        trim(
            &items,
            keepingSelectedIndex: &selectedIndex,
            maximumItemCount: maximumItemCount
        )
    }

    /// Remove entries farthest behind the selected item first, then trim the
    /// tail only if necessary. The selected wallpaper is always retained.
    static func trim(
        _ items: inout [WallpaperItem],
        keepingSelectedIndex selectedIndex: inout Int,
        maximumItemCount: Int = WallpaperHistory.maximumItemCount
    ) {
        guard maximumItemCount > 0, items.count > maximumItemCount else { return }

        var excess = items.count - maximumItemCount
        let removableBeforeSelection = min(selectedIndex, excess)
        if removableBeforeSelection > 0 {
            items.removeFirst(removableBeforeSelection)
            selectedIndex -= removableBeforeSelection
            excess -= removableBeforeSelection
        }

        if excess > 0 {
            items.removeLast(excess)
        }
    }
}
