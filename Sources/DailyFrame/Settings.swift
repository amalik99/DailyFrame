import Combine
import Foundation

/// User preferences, backed by `UserDefaults`. Exposed as an `ObservableObject`
/// so SwiftUI views can bind directly to each setting.
@MainActor
final class Settings: ObservableObject {
    private let defaults: UserDefaults

    private enum Key {
        static let source = "source"
        static let applyToAllDisplays = "applyToAllDisplays"
        static let showCredit = "showCredit"
        static let saveToFolder = "saveToFolder"
        static let bingMarket = "bingMarket"
        static let lastChangeDay = "lastChangeDay"
        static let changeInterval = "changeInterval"
        static let lastChangeDate = "lastChangeDate"
    }

    @Published var source: SourceKind {
        didSet { defaults.set(source.rawValue, forKey: Key.source) }
    }
    @Published var applyToAllDisplays: Bool {
        didSet { defaults.set(applyToAllDisplays, forKey: Key.applyToAllDisplays) }
    }
    @Published var showCredit: Bool {
        didSet { defaults.set(showCredit, forKey: Key.showCredit) }
    }
    @Published var saveToFolder: Bool {
        didSet { defaults.set(saveToFolder, forKey: Key.saveToFolder) }
    }
    @Published var bingMarket: String {
        didSet { defaults.set(bingMarket, forKey: Key.bingMarket) }
    }
    @Published var changeInterval: WallpaperChangeInterval {
        didSet { defaults.set(changeInterval.rawValue, forKey: Key.changeInterval) }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        defaults.register(defaults: [
            Key.source: SourceKind.bing.rawValue,
            Key.applyToAllDisplays: true,
            Key.showCredit: true,
            Key.saveToFolder: false,
            Key.bingMarket: "en-US",
            Key.changeInterval: WallpaperChangeInterval.daily.rawValue,
        ])

        source = SourceKind(rawValue: defaults.string(forKey: Key.source) ?? "") ?? .bing
        applyToAllDisplays = defaults.bool(forKey: Key.applyToAllDisplays)
        showCredit = defaults.bool(forKey: Key.showCredit)
        saveToFolder = defaults.bool(forKey: Key.saveToFolder)
        bingMarket = defaults.string(forKey: Key.bingMarket) ?? "en-US"
        changeInterval = WallpaperChangeInterval(
            rawValue: defaults.string(forKey: Key.changeInterval) ?? ""
        ) ?? .daily
    }

    /// The calendar day (`yyyy-MM-dd`) on which the wallpaper was last changed.
    /// Used to decide whether a fresh daily wallpaper is due. Not user-facing.
    var lastChangeDay: String? {
        get { defaults.string(forKey: Key.lastChangeDay) }
        set { defaults.set(newValue, forKey: Key.lastChangeDay) }
    }

    /// Exact time of the most recent automatic or explicit Change action.
    /// Used only for sub-daily Unsplash scheduling.
    var lastChangeDate: Date? {
        get { defaults.object(forKey: Key.lastChangeDate) as? Date }
        set { defaults.set(newValue, forKey: Key.lastChangeDate) }
    }
}
