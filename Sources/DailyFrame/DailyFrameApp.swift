import SwiftUI

/// Daily Frame — a minimal macOS menu bar app that sets a fresh desktop
/// wallpaper every day, from Bing or Unsplash.
///
/// By Amit Malik (https://amitmalik.net) · https://github.com/amalik99/DailyFrame
@main
struct DailyFrameApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        MenuBarExtra("Daily Frame", systemImage: "photo.artframe") {
            MenuView()
                .environmentObject(delegate.state)
                .environmentObject(delegate.state.settings)
        }
        .menuBarExtraStyle(.window)
    }
}

/// Hosts the shared `AppState` and performs launch-time setup. The app runs as
/// a menu bar accessory (no Dock icon) — see `LSUIElement` in Info.plist.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let state = AppState()
    private lazy var globalShortcutController = GlobalShortcutController(state: state)

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        state.start()
        globalShortcutController.start()
    }
}
