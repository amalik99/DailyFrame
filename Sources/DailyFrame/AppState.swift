import AppKit
import Combine
import os
import SwiftUI

/// The app's single source of truth: owns settings, drives automatic refreshes,
/// and exposes the actions the menu invokes (Change / Next / Previous).
@MainActor
final class AppState: ObservableObject {
    let settings: Settings

    /// The wallpaper currently applied (newest first in `history`).
    @Published private(set) var current: WallpaperItem?
    /// Local file of the applied image, used for the menu thumbnail.
    @Published private(set) var currentFileURL: URL?
    /// True while a fetch/apply is in flight, to disable buttons.
    @Published private(set) var isWorking = false
    /// Last error message, surfaced in the menu.
    @Published var statusMessage: String?
    /// Mirror of the `SMAppService` login-item state.
    @Published var launchAtLogin: Bool

    private let manager = WallpaperManager()
    /// Recently fetched wallpapers, newest first; `index` is what's displayed.
    private var history: [WallpaperItem] = []
    private var index = 0
    private var refreshTimer: Timer?
    private let log = Logger(subsystem: "ai.cloudlabs.dailyframe", category: "AppState")

    init() {
        self.settings = Settings()
        self.launchAtLogin = LoginItem.isEnabled
    }

    // MARK: - Lifecycle

    /// Called once at launch: wires observers and applies a wallpaper if due.
    func start() {
        // Re-apply when displays change (e.g. a monitor is connected).
        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.reapplyCurrent() }
        }

        // Check for a due wallpaper when the Mac wakes from sleep.
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in await self?.refreshIfNeeded() }
        }

        Task { await refreshIfNeeded() }
    }

    // MARK: - Actions

    /// Whether a newer image than the one shown is available.
    var canGoNewer: Bool { index > 0 }
    /// Whether an older image is available (Unsplash can always fetch more).
    var canGoOlder: Bool { index + 1 < history.count || settings.source == .unsplash }

    /// Force a fresh fetch and apply the newest image (the "Change" button).
    func changeNow() {
        Task {
            let succeeded = await run {
                let list = try await self.fetchList()
                self.history = list
                self.index = 0
                try await self.performApply(list[0])
                self.recordChange()
            }
            self.scheduleRefreshCheck(retryAfterFailure: !succeeded)
        }
    }

    /// Show a newer wallpaper.
    func next() { Task { await run { try await self.shift(-1) } } }

    /// Show an older wallpaper, fetching more if needed.
    func previous() { Task { await run { try await self.shift(1) } } }

    /// Re-apply the current image (after a display or settings change).
    func reapplyCurrent() {
        guard let item = current else { return }
        Task { await run { try await self.performApply(item) } }
    }

    /// Toggle "Launch at login".
    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            try LoginItem.setEnabled(enabled)
        } catch {
            statusMessage = "Couldn't update login item: \(error.localizedDescription)"
            log.error("login item: \(error.localizedDescription, privacy: .public)")
        }
        launchAtLogin = LoginItem.isEnabled
    }

    /// Switch wallpaper source and immediately load from the new one.
    func reloadForSourceChange() {
        history = []
        index = 0
        changeNow()
    }

    /// Re-evaluate immediately when the user changes the Unsplash interval.
    func refreshIntervalChanged() {
        Task { await refreshIfNeeded() }
    }

    // MARK: - Automatic refresh

    /// Apply a new wallpaper if the effective interval has elapsed.
    func refreshIfNeeded() async {
        guard isRefreshDue() else {
            scheduleRefreshCheck()
            return
        }

        let succeeded = await run {
            try await self.performAutomaticChange()
            self.recordChange()
        }
        scheduleRefreshCheck(retryAfterFailure: !succeeded)
    }

    private var effectiveChangeInterval: WallpaperChangeInterval {
        settings.source == .bing ? .daily : settings.changeInterval
    }

    private func isRefreshDue(now: Date = Date()) -> Bool {
        guard current != nil else { return true }
        if effectiveChangeInterval == .daily {
            return settings.lastChangeDay != Self.dayString(now)
        }
        return effectiveChangeInterval.isDue(
            lastChangeAt: settings.lastChangeDate,
            now: now
        )
    }

    private func recordChange(at date: Date = Date()) {
        settings.lastChangeDay = Self.dayString(date)
        settings.lastChangeDate = date
    }

    private func scheduleRefreshCheck(retryAfterFailure: Bool = false) {
        refreshTimer?.invalidate()

        let timer: Timer
        if effectiveChangeInterval == .daily {
            // Preserve the existing low-frequency calendar-day check.
            timer = Timer(timeInterval: 1800, repeats: true) { [weak self] _ in
                Task { @MainActor in await self?.refreshIfNeeded() }
            }
            timer.tolerance = 300
        } else {
            guard let timeInterval = effectiveChangeInterval.timeInterval else {
                preconditionFailure("Sub-daily intervals must define a duration")
            }
            let retryDate = Date().addingTimeInterval(1800)
            let dueDate = settings.lastChangeDate.map {
                $0.addingTimeInterval(timeInterval)
            } ?? Date()
            let fireDate = retryAfterFailure ? retryDate : max(Date(), dueDate)
            timer = Timer(fire: fireDate, interval: 0, repeats: false) { [weak self] _ in
                Task { @MainActor in await self?.refreshIfNeeded() }
            }
            timer.tolerance = 60
        }

        RunLoop.main.add(timer, forMode: .common)
        refreshTimer = timer
    }

    // MARK: - Internals

    /// Run `work`, serializing it behind `isWorking` and surfacing errors.
    @discardableResult
    private func run(_ work: @escaping () async throws -> Void) async -> Bool {
        guard !isWorking else { return false }
        isWorking = true
        statusMessage = nil
        do {
            try await work()
        } catch {
            statusMessage = error.localizedDescription
            log.error("\(error.localizedDescription, privacy: .public)")
            isWorking = false
            return false
        }
        isWorking = false
        return true
    }

    private func shift(_ delta: Int) async throws {
        guard !history.isEmpty else { return }
        var target = index + delta
        if target >= history.count {
            await fetchMore()
            target = index + delta
        }
        guard target >= 0, target < history.count else { return }
        index = target
        try await performApply(history[index])
    }

    /// Bing needs a fresh fetch for its new daily item. Unsplash rotates the
    /// already-fetched list and only asks the provider for more at the end.
    private func performAutomaticChange() async throws {
        if settings.source == .unsplash, !history.isEmpty {
            if index + 1 >= history.count {
                await fetchMore()
            }
            index = index + 1 < history.count ? index + 1 : 0
            try await performApply(history[index])
            return
        }

        let list = try await fetchList()
        history = list
        index = 0
        try await performApply(list[0])
    }

    /// Append any not-yet-seen wallpapers from a fresh fetch (grows the Unsplash
    /// list; Bing's fixed archive simply yields nothing new).
    private func fetchMore() async {
        guard let more = try? await fetchList() else { return }
        let existing = Set(history.map(\.id))
        history.append(contentsOf: more.filter { !existing.contains($0.id) })
    }

    private func performApply(_ item: WallpaperItem) async throws {
        let fileURL = try await manager.apply(
            item,
            allDisplays: settings.applyToAllDisplays,
            saveCopy: settings.saveToFolder
        )
        current = item
        currentFileURL = fileURL
    }

    private func makeSource() -> WallpaperSource {
        switch settings.source {
        case .bing: return BingSource(market: settings.bingMarket)
        case .unsplash: return UnsplashSource()
        }
    }

    private func fetchList() async throws -> [WallpaperItem] {
        let size = primaryPixelSize()
        return try await makeSource().fetch(width: size.width, height: size.height)
    }

    private func primaryPixelSize() -> (width: Int, height: Int) {
        guard let screen = NSScreen.main else { return (2560, 1600) }
        let scale = screen.backingScaleFactor
        return (Int(screen.frame.width * scale), Int(screen.frame.height * scale))
    }

    static func dayString(_ date: Date = Date()) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }
}
