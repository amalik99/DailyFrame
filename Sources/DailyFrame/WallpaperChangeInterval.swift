import Foundation

/// How often Unsplash may automatically advance. Bing remains daily because
/// its feed publishes only one new image per calendar day.
enum WallpaperChangeInterval: String, CaseIterable, Hashable, Identifiable, Sendable {
    case daily
    case twelveHours
    case sixHours
    case threeHours
    case oneHour

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .daily: return "Daily"
        case .twelveHours: return "12 hours"
        case .sixHours: return "6 hours"
        case .threeHours: return "3 hours"
        case .oneHour: return "1 hour"
        }
    }

    /// Fixed-duration intervals. Daily deliberately retains the existing
    /// calendar-day behavior instead of becoming an exact 24-hour duration.
    var timeInterval: TimeInterval? {
        switch self {
        case .daily: return nil
        case .twelveHours: return 12 * 60 * 60
        case .sixHours: return 6 * 60 * 60
        case .threeHours: return 3 * 60 * 60
        case .oneHour: return 60 * 60
        }
    }

    func isDue(
        lastChangeAt: Date?,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> Bool {
        guard let lastChangeAt else { return true }

        if self == .daily {
            return !calendar.isDate(lastChangeAt, inSameDayAs: now)
        }

        guard let timeInterval else {
            preconditionFailure("Sub-daily intervals must define a duration")
        }
        return now.timeIntervalSince(lastChangeAt) >= timeInterval
    }
}
