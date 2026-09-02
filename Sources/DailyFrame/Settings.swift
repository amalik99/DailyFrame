import Combine
import Foundation

/// User preferences, backed by `UserDefaults`. Exposed as an `ObservableObject`
/// so SwiftUI views can bind directly to each setting.
@MainActor
final class Settings: ObservableObject {
    /// Persisted visibility read by the native menu-bar controller.
    nonisolated static let showMenuBarIconKey = "showMenuBarIcon"

    private let defaults: UserDefaults

    private enum Key {
        static let source = "source"
        static let applyToAllDisplays = "applyToAllDisplays"
        static let showMenuBarIcon = Settings.showMenuBarIconKey
        static let showCredit = "showCredit"
        static let saveToFolder = "saveToFolder"
        static let bingMarket = "bingMarket"
        static let lastChangeDay = "lastChangeDay"
    }

    @Published var source: SourceKind {
        didSet { defaults.set(source.rawValue, forKey: Key.source) }
    }
    @Published var applyToAllDisplays: Bool {
        didSet { defaults.set(applyToAllDisplays, forKey: Key.applyToAllDisplays) }
    }
    @Published var showMenuBarIcon: Bool {
        didSet { defaults.set(showMenuBarIcon, forKey: Key.showMenuBarIcon) }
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

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        defaults.register(defaults: [
            Key.source: SourceKind.bing.rawValue,
            Key.applyToAllDisplays: true,
            Key.showMenuBarIcon: true,
            Key.showCredit: true,
            Key.saveToFolder: false,
            Key.bingMarket: "en-US",
        ])

        source = SourceKind(rawValue: defaults.string(forKey: Key.source) ?? "") ?? .bing
        applyToAllDisplays = defaults.bool(forKey: Key.applyToAllDisplays)
        showMenuBarIcon = defaults.bool(forKey: Key.showMenuBarIcon)
        showCredit = defaults.bool(forKey: Key.showCredit)
        saveToFolder = defaults.bool(forKey: Key.saveToFolder)
        bingMarket = defaults.string(forKey: Key.bingMarket) ?? "en-US"
    }

    /// The calendar day (`yyyy-MM-dd`) on which the wallpaper was last changed.
    /// Used to decide whether a fresh daily wallpaper is due. Not user-facing.
    var lastChangeDay: String? {
        get { defaults.string(forKey: Key.lastChangeDay) }
        set { defaults.set(newValue, forKey: Key.lastChangeDay) }
    }
}
