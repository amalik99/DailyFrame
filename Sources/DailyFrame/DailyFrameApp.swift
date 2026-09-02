import AppKit
import Combine
import SwiftUI

enum MenuBarLaunchPolicy {
    /// Login-item launches identify themselves in the open-application event's
    /// property-data parameter. `keyAELaunchedAsLogInItem` is the value, not an
    /// Apple-event attribute keyword.
    static func isLoginItemLaunch(_ event: NSAppleEventDescriptor?) -> Bool {
        guard let event,
              event.eventClass == kCoreEventClass,
              event.eventID == kAEOpenApplication else { return false }
        return event.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue
            == keyAELaunchedAsLogInItem
    }

    /// Login-item launches honor the persisted choice. A direct user launch is
    /// an intentional recovery action and restores the menu-bar icon.
    static func shouldRestoreIcon(isLoginItemLaunch: Bool) -> Bool {
        !isLoginItemLaunch
    }
}

/// Daily Frame — a minimal macOS menu bar app that sets a fresh desktop
/// wallpaper every day, from Bing or Unsplash.
///
/// By Amit Malik (https://amitmalik.net) · https://github.com/amalik99/DailyFrame
@main
struct DailyFrameApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        SwiftUI.Settings {
            SettingsWindowView()
                .environmentObject(delegate.state)
                .environmentObject(delegate.state.settings)
        }
    }
}

/// Hosts the shared `AppState` and performs launch-time setup. The app runs as
/// a menu bar accessory (no Dock icon) — see `LSUIElement` in Info.plist.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var menuBarController: MenuBarController?
    private var menuBarVisibilityCancellable: AnyCancellable?
    let state = AppState()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        if MenuBarLaunchPolicy.shouldRestoreIcon(
            isLoginItemLaunch: MenuBarLaunchPolicy.isLoginItemLaunch(
                NSAppleEventManager.shared().currentAppleEvent
            )
        ) {
            state.settings.showMenuBarIcon = true
        }

        let menuBarController = MenuBarController(state: state)
        self.menuBarController = menuBarController
        menuBarVisibilityCancellable = state.settings.$showMenuBarIcon
            .removeDuplicates()
            .sink { [weak menuBarController] isVisible in
                menuBarController?.setVisible(isVisible)
            }

        state.start()
    }

    /// Reopening the running app from Finder or Spotlight restores its icon.
    func applicationShouldHandleReopen(
        _ sender: NSApplication,
        hasVisibleWindows flag: Bool
    ) -> Bool {
        state.settings.showMenuBarIcon = true
        return false
    }
}
