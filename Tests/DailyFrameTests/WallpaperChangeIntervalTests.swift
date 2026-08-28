import XCTest
@testable import DailyFrame

final class WallpaperChangeIntervalTests: XCTestCase {
    func testSubDailyDurations() {
        XCTAssertEqual(WallpaperChangeInterval.twelveHours.timeInterval, 43_200)
        XCTAssertEqual(WallpaperChangeInterval.sixHours.timeInterval, 21_600)
        XCTAssertEqual(WallpaperChangeInterval.threeHours.timeInterval, 10_800)
        XCTAssertEqual(WallpaperChangeInterval.oneHour.timeInterval, 3_600)
        XCTAssertNil(WallpaperChangeInterval.daily.timeInterval)
    }

    func testSubDailyDueCheck() {
        let now = Date(timeIntervalSinceReferenceDate: 100_000)
        XCTAssertTrue(WallpaperChangeInterval.oneHour.isDue(
            lastChangeAt: now.addingTimeInterval(-3_600), now: now))
        XCTAssertFalse(WallpaperChangeInterval.oneHour.isDue(
            lastChangeAt: now.addingTimeInterval(-3_599), now: now))
        XCTAssertTrue(WallpaperChangeInterval.oneHour.isDue(
            lastChangeAt: nil, now: now))
    }

    func testDailyDueCheckUsesCalendarDays() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let today = calendar.date(from: DateComponents(
            year: 2026, month: 8, day: 28, hour: 9
        ))!
        let laterToday = calendar.date(byAdding: .hour, value: 6, to: today)!
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today)!

        XCTAssertFalse(WallpaperChangeInterval.daily.isDue(
            lastChangeAt: today,
            now: laterToday,
            calendar: calendar
        ))
        XCTAssertTrue(WallpaperChangeInterval.daily.isDue(
            lastChangeAt: yesterday,
            now: today,
            calendar: calendar
        ))
        XCTAssertTrue(WallpaperChangeInterval.daily.isDue(
            lastChangeAt: nil,
            now: today,
            calendar: calendar
        ))
    }

    @MainActor
    func testSettingDefaultsToDailyAndPersists() {
        let suiteName = "WallpaperChangeIntervalTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = Settings(defaults: defaults)
        XCTAssertEqual(settings.changeInterval, .daily)

        settings.changeInterval = .threeHours
        XCTAssertEqual(Settings(defaults: defaults).changeInterval, .threeHours)
    }
}
