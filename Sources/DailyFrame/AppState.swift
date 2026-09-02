import AppKit
import Combine
import os
import SwiftUI

/// The app's single source of truth: owns settings, drives the daily refresh,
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
    private let historyDefaults: UserDefaults
    /// Successfully applied wallpapers, newest first; `index` is displayed.
    private var history: [WallpaperItem] = []
    private var index = 0
    private var dailyTimer: Timer?
    private let log = Logger(subsystem: "ai.cloudlabs.dailyframe", category: "AppState")

    init(defaults: UserDefaults = .standard) {
        self.settings = Settings(defaults: defaults)
        self.launchAtLogin = LoginItem.isEnabled
        self.historyDefaults = defaults

        let snapshot = WallpaperHistory.load(from: defaults)
        history = snapshot.items
        index = snapshot.selectedIndex
        if let restored = history[safe: index] {
            current = restored
            let cachedURL = WallpaperManager.cachedFileURL(for: restored)
            if FileManager.default.fileExists(atPath: cachedURL.path) {
                currentFileURL = cachedURL
            }
        }
    }

    // MARK: - Lifecycle

    /// Called once at launch: wires observers, starts the daily timer, and
    /// applies today's wallpaper if one isn't already set for today.
    func start() {
        scheduleDailyCheck()

        // Re-apply when displays change (e.g. a monitor is connected).
        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.reapplyCurrent() }
        }

        // Check for a fresh daily wallpaper when the Mac wakes from sleep.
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
    /// Whether an older displayed wallpaper is available in actual history.
    var canGoOlder: Bool { index + 1 < history.count }

    /// Force a fresh fetch and apply the newest image (the "Change" button).
    func changeNow() {
        Task {
            await run {
                let list = try await self.fetchList()
                let item = self.newCandidate(from: list)
                try await self.performApply(item)
                self.recordInHistory(item)
                self.settings.lastChangeDay = Self.dayString()
            }
        }
    }

    /// Show a newer wallpaper.
    func next() { Task { await run { try await self.shift(-1) } } }

    /// Show an older wallpaper that was previously displayed.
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
        changeNow()
    }

    // MARK: - Daily refresh

    /// Apply a new wallpaper if one hasn't been set today.
    func refreshIfNeeded() async {
        if settings.lastChangeDay == Self.dayString(), current != nil { return }
        await run {
            let list = try await self.fetchList()
            let item = self.newCandidate(from: list)
            try await self.performApply(item)
            self.recordInHistory(item)
            self.settings.lastChangeDay = Self.dayString()
        }
    }

    private func scheduleDailyCheck() {
        dailyTimer?.invalidate()
        // A day boundary can pass while the app runs; poll every 30 minutes.
        let timer = Timer(timeInterval: 1800, repeats: true) { [weak self] _ in
            Task { @MainActor in await self?.refreshIfNeeded() }
        }
        RunLoop.main.add(timer, forMode: .common)
        dailyTimer = timer
    }

    // MARK: - Internals

    /// Run `work`, serializing it behind `isWorking` and surfacing errors.
    private func run(_ work: @escaping () async throws -> Void) async {
        guard !isWorking else { return }
        isWorking = true
        statusMessage = nil
        do {
            try await work()
        } catch {
            statusMessage = error.localizedDescription
            log.error("\(error.localizedDescription, privacy: .public)")
        }
        isWorking = false
    }

    private func shift(_ delta: Int) async throws {
        guard !history.isEmpty else { return }
        let target = index + delta
        guard target >= 0, target < history.count else { return }
        try await performApply(history[target])
        index = target
        persistHistory()
    }

    private func newCandidate(from items: [WallpaperItem]) -> WallpaperItem {
        let seen = Set(history.map(\.id))
        return items.first { !seen.contains($0.id) }
            ?? items.first { $0.id != current?.id }
            ?? items[0]
    }

    private func recordInHistory(_ item: WallpaperItem) {
        WallpaperHistory.record(item, in: &history, selectedIndex: &index)
        persistHistory()
    }

    private func persistHistory() {
        WallpaperHistory.save(history, selectedIndex: index, to: historyDefaults)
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
        let items = try await makeSource().fetch(width: size.width, height: size.height)
        return Array(items.prefix(WallpaperHistory.maximumItemCount))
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

private extension Collection {
    subscript(safe index: Index) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
