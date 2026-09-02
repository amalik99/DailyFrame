import AppKit
import SwiftUI

/// Owns the native status item and hosts the existing SwiftUI menu in a
/// popover. Explicit ownership is necessary to remove and recreate the item
/// without retaining SwiftUI's highlighted MenuBarExtra presentation state.
@MainActor
final class MenuBarController: NSObject, NSPopoverDelegate {
    private let state: AppState
    private var statusItem: NSStatusItem?
    private var popover: NSPopover?
    private var removeAfterPopoverCloses = false

    init(state: AppState) {
        self.state = state
        super.init()
    }

    func setVisible(_ isVisible: Bool) {
        if isVisible {
            removeAfterPopoverCloses = false
            insertStatusItemIfNeeded()
        } else {
            removeStatusItemWhenReady()
        }
    }

    private func insertStatusItemIfNeeded() {
        guard statusItem == nil else { return }
        removeAfterPopoverCloses = false

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            let image = NSImage(
                systemSymbolName: "photo.artframe",
                accessibilityDescription: "Daily Frame"
            )
            image?.isTemplate = true
            button.image = image
            button.toolTip = "Daily Frame"
            button.target = self
            button.action = #selector(togglePopover(_:))
        }
        statusItem = item
    }

    private func removeStatusItemWhenReady() {
        guard statusItem != nil else { return }
        if let popover, popover.isShown {
            removeAfterPopoverCloses = true
            popover.performClose(nil)
        } else {
            removeStatusItem()
        }
    }

    private func removeStatusItem() {
        guard let statusItem else { return }
        statusItem.button?.highlight(false)
        NSStatusBar.system.removeStatusItem(statusItem)
        self.statusItem = nil
        popover?.delegate = nil
        popover = nil
        removeAfterPopoverCloses = false
    }

    @objc private func togglePopover(_ sender: NSStatusBarButton) {
        if let popover, popover.isShown {
            popover.performClose(sender)
            return
        }

        let popover = makePopover()
        self.popover = popover
        popover.show(relativeTo: sender.bounds, of: sender, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
    }

    private func makePopover() -> NSPopover {
        let rootView = MenuView()
            .environmentObject(state)
            .environmentObject(state.settings)
        let hostingController = NSHostingController(rootView: rootView)
        hostingController.sizingOptions = [.preferredContentSize]

        let popover = NSPopover()
        popover.behavior = .transient
        popover.animates = true
        popover.contentViewController = hostingController
        popover.delegate = self
        return popover
    }

    func popoverDidClose(_ notification: Notification) {
        statusItem?.button?.highlight(false)
        guard removeAfterPopoverCloses else { return }

        // Let AppKit finish the popover's close event before destroying its
        // status item. Restoring later creates both objects from scratch.
        DispatchQueue.main.async { [weak self] in
            guard let self, self.removeAfterPopoverCloses else { return }
            self.removeStatusItem()
        }
    }
}
