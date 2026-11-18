/// Why a hotkey could not be registered (SW-27).
package enum HotkeyError: Error, Equatable {
    /// `RegisterEventHotKey` returned this `OSStatus`, such as
    /// `eventHotKeyExistsErr` (-9878) when another app holds the key.
    case registrationFailed(status: Int32)
}
