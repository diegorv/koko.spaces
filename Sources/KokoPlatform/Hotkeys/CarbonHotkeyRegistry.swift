// Copied from Plonk (MIT, Copyright (c) 2026 ostapondo), App/Sources/plonk/HotkeyManager.swift;
// trimmed to one hotkey per registration, with the signature checked and presses handled synchronously.
import Carbon.HIToolbox

/// System-wide hotkeys through Carbon `RegisterEventHotKey`, which needs no
/// permission and swallows the key, so it never reaches the focused app. The
/// press handler is installed on the application event target, which the main
/// run loop dispatches (SW-8).
@MainActor
package final class CarbonHotkeyRegistry: HotkeyRegistry {
    /// 'KOKO': every hotkey koko registers carries it, and a press with any
    /// other signature is passed on untouched.
    private nonisolated static let signature = OSType(0x4B4F_4B4F)

    private final class Registration: HotkeyRegistration {
        private let id: UInt32
        private var ref: EventHotKeyRef?
        private weak var registry: CarbonHotkeyRegistry?

        init(id: UInt32, ref: EventHotKeyRef, registry: CarbonHotkeyRegistry) {
            self.id = id
            self.ref = ref
            self.registry = registry
        }

        func unregister() {
            guard let ref else { return }
            UnregisterEventHotKey(ref)
            self.ref = nil
            registry?.handlers[id] = nil
        }
    }

    private var handlers: [UInt32: @MainActor () -> Void] = [:]
    private var nextID: UInt32 = 1
    private var pressHandler: EventHandlerRef?
    /// Where the `hotkeys` lines go; the default writes the unified log only.
    private let eventLog: EventLog

    package init(eventLog: EventLog = EventLog(.hotkeys)) {
        self.eventLog = eventLog
    }

    isolated deinit {
        if let pressHandler { RemoveEventHandler(pressHandler) }
    }

    package func register(_ hotkey: Hotkey, onPress: @escaping @MainActor () -> Void) throws(HotkeyError)
        -> any HotkeyRegistration
    {
        try installPressHandlerIfNeeded()
        let id = nextID
        nextID += 1
        var ref: EventHotKeyRef?
        let status = RegisterEventHotKey(
            hotkey.keyCode, hotkey.modifiers.rawValue, EventHotKeyID(signature: Self.signature, id: id),
            GetApplicationEventTarget(), 0, &ref)
        guard status == noErr, let ref else {
            eventLog.log(level: .error, "Hotkey \(hotkey.keyCode) not registered: status \(status)")
            throw .registrationFailed(status: status)
        }
        handlers[id] = onPress
        return Registration(id: id, ref: ref, registry: self)
    }

    /// Installs the one press handler for every hotkey; a failure is reported
    /// as the registration's failure, since no press could arrive.
    private func installPressHandlerIfNeeded() throws(HotkeyError) {
        guard pressHandler == nil else { return }
        var pressed = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        // SW-37: the handler holds `self` unretained; `deinit` removes it.
        let context = Unmanaged.passUnretained(self).toOpaque()
        let status = InstallEventHandler(
            GetApplicationEventTarget(),
            { _, event, context in
                guard let event, let context else { return OSStatus(eventNotHandledErr) }
                var hotkeyID = EventHotKeyID()
                let status = GetEventParameter(
                    event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
                    MemoryLayout<EventHotKeyID>.size, nil, &hotkeyID)
                guard status == noErr, hotkeyID.signature == CarbonHotkeyRegistry.signature else {
                    return OSStatus(eventNotHandledErr)
                }
                let id = hotkeyID.id
                // SW-8: the application event target is dispatched on the main thread.
                return MainActor.assumeIsolated {
                    Unmanaged<CarbonHotkeyRegistry>.fromOpaque(context).takeUnretainedValue().press(id)
                }
            }, 1, &pressed, context, &pressHandler)
        guard status == noErr else {
            eventLog.log(level: .error, "The hotkey handler was not installed: status \(status)")
            throw .registrationFailed(status: status)
        }
    }

    /// Runs the hotkey's handler at once (SW-8); a press of a hotkey no longer
    /// registered is passed on.
    private func press(_ id: UInt32) -> OSStatus {
        guard let handler = handlers[id] else { return OSStatus(eventNotHandledErr) }
        handler()
        return noErr
    }
}
