import AppKit
import KokoPlatform

/// Takes the key presses koko's own windows receive while a Settings row
/// records, through an `NSEvent` local monitor: each press is handed on as
/// a hotkey and swallowed, so ⌘W or ⌘Q record instead of acting. What a
/// press becomes is decided by `HotkeyRow.recording(_:in:)`.
final class HotkeyRecorder {
    private var monitor: Any?

    /// Hands every key-down to `onPress` until `stop()`; a second start
    /// replaces the first.
    func start(onPress: @escaping (Hotkey) -> Void) {
        stop()
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            // A local monitor runs on the main thread, where the event is dispatched.
            MainActor.assumeIsolated { onPress(Hotkey(keyCode: event.keyCode, eventFlags: event.modifierFlags)) }
            return nil
        }
    }

    func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }
}
