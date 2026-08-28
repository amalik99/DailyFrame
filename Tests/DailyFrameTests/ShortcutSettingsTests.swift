import XCTest
@testable import DailyFrame

final class ShortcutSettingsTests: XCTestCase {
    @MainActor
    func testGlobalShortcutIsOptInAndPersists() {
        let suiteName = "ShortcutSettingsTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = Settings(defaults: defaults)
        XCTAssertFalse(settings.globalShortcutEnabled)

        settings.globalShortcutEnabled = true
        let restored = Settings(defaults: defaults)
        XCTAssertTrue(restored.globalShortcutEnabled)
    }
}
