import Combine
import Foundation

/// User preferences, backed by `UserDefaults`. Exposed as an `ObservableObject`
/// so SwiftUI views can bind directly to each setting.
@MainActor
final class Settings: ObservableObject {
    private let defaults: UserDefaults

    private enum Key {
        static let globalShortcutEnabled = "globalShortcutEnabled"
        static let source = "source"
        static let applyToAllDisplays = "applyToAllDisplays"
        static let showCredit = "showCredit"
        static let saveToFolder = "saveToFolder"
        static let bingMarket = "bingMarket"
        static let lastChangeDay = "lastChangeDay"
    }

    @Published var globalShortcutEnabled: Bool {
        didSet {
            defaults.set(globalShortcutEnabled, forKey: Key.globalShortcutEnabled)
            NotificationCenter.default.post(name: .globalShortcutSettingChanged, object: nil)
        }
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

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        defaults.register(defaults: [
            Key.globalShortcutEnabled: false,
            Key.source: SourceKind.bing.rawValue,
            Key.applyToAllDisplays: true,
            Key.showCredit: true,
            Key.saveToFolder: false,
            Key.bingMarket: "en-US",
        ])

        globalShortcutEnabled = defaults.bool(forKey: Key.globalShortcutEnabled)
        source = SourceKind(rawValue: defaults.string(forKey: Key.source) ?? "") ?? .bing
        applyToAllDisplays = defaults.bool(forKey: Key.applyToAllDisplays)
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
