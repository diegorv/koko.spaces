/// The seam through which koko registers system-wide hotkeys (SW-15). The live
/// implementation wraps Carbon `RegisterEventHotKey`; a fake records the
/// registrations and presses them on a test's command.
@MainActor
package protocol HotkeyRegistry: AnyObject {
    /// Registers `hotkey` for every app; `onPress` runs on the main actor each
    /// time it is pressed, until the returned registration is unregistered.
    func register(_ hotkey: Hotkey, onPress: @escaping @MainActor () -> Void) throws(HotkeyError)
        -> any HotkeyRegistration
}
