import Carbon.HIToolbox
import Foundation
import os

extension Notification.Name {
    static let globalShortcutSettingChanged = Notification.Name(
        "ai.cloudlabs.dailyframe.globalShortcutSettingChanged"
    )
}

/// Owns registration for the lifetime of the app and reacts to the opt-in
/// preference without coupling hot-key lifecycle to wallpaper scheduling.
@MainActor
final class GlobalShortcutController {
    private unowned let state: AppState
    private var hotKey: GlobalHotKey?
    private var settingsObserver: NSObjectProtocol?
    private let log = Logger(
        subsystem: "ai.cloudlabs.dailyframe",
        category: "GlobalShortcut"
    )

    init(state: AppState) {
        self.state = state
    }

    deinit {
        if let settingsObserver {
            NotificationCenter.default.removeObserver(settingsObserver)
        }
    }

    func start() {
        updateRegistration()
        settingsObserver = NotificationCenter.default.addObserver(
            forName: .globalShortcutSettingChanged,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.updateRegistration() }
        }
    }

    private func updateRegistration() {
        hotKey?.unregister()
        hotKey = nil

        guard state.settings.globalShortcutEnabled else { return }

        let hotKey = GlobalHotKey { [weak state = state] in
            Task { @MainActor in state?.nextWallpaper() }
        }
        do {
            try hotKey.register()
            self.hotKey = hotKey
        } catch {
            state.settings.globalShortcutEnabled = false
            state.statusMessage = error.localizedDescription
            log.error("\(error.localizedDescription, privacy: .public)")
        }
    }
}

/// Registers the fixed ⌃⌥⌘N system-wide shortcut without monitoring the
/// keyboard event stream or requiring Accessibility permission.
final class GlobalHotKey {
    private static let signature: OSType = 0x4446524D // "DFRM"
    private static let identifier: UInt32 = 1

    private let action: () -> Void
    private var hotKey: EventHotKeyRef?
    private var eventHandler: EventHandlerRef?

    init(action: @escaping () -> Void) {
        self.action = action
    }

    deinit {
        unregister()
    }

    func register() throws {
        unregister()

        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        let userData = Unmanaged.passUnretained(self).toOpaque()
        let handlerStatus = InstallEventHandler(
            GetApplicationEventTarget(), Self.handleEvent,
            1, &eventType, userData, &eventHandler
        )
        guard handlerStatus == noErr else {
            throw GlobalHotKeyError.registrationFailed(handlerStatus)
        }

        let hotKeyID = EventHotKeyID(
            signature: Self.signature,
            id: Self.identifier
        )
        let modifiers = UInt32(controlKey | optionKey | cmdKey)
        let hotKeyStatus = RegisterEventHotKey(
            UInt32(kVK_ANSI_N), modifiers, hotKeyID,
            GetApplicationEventTarget(), UInt32(kEventHotKeyExclusive), &hotKey
        )
        guard hotKeyStatus == noErr else {
            unregister()
            throw GlobalHotKeyError.registrationFailed(hotKeyStatus)
        }
    }

    func unregister() {
        if let hotKey {
            UnregisterEventHotKey(hotKey)
            self.hotKey = nil
        }
        if let eventHandler {
            RemoveEventHandler(eventHandler)
            self.eventHandler = nil
        }
    }

    private static let handleEvent: EventHandlerUPP = { _, event, userData in
        guard let event, let userData else { return OSStatus(eventNotHandledErr) }

        var hotKeyID = EventHotKeyID()
        let status = GetEventParameter(
            event,
            EventParamName(kEventParamDirectObject),
            EventParamType(typeEventHotKeyID),
            nil,
            MemoryLayout<EventHotKeyID>.size,
            nil,
            &hotKeyID
        )
        guard status == noErr,
              hotKeyID.signature == GlobalHotKey.signature,
              hotKeyID.id == GlobalHotKey.identifier else {
            return OSStatus(eventNotHandledErr)
        }

        let instance = Unmanaged<GlobalHotKey>
            .fromOpaque(userData)
            .takeUnretainedValue()
        DispatchQueue.main.async {
            instance.action()
        }
        return noErr
    }
}

private enum GlobalHotKeyError: LocalizedError {
    case registrationFailed(OSStatus)

    var errorDescription: String? {
        switch self {
        case .registrationFailed(let status):
            return "Couldn't register the global shortcut (error \(status))."
        }
    }
}
