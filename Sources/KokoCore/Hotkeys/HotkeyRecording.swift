/// What a key press on a recording hotkey row gives (`HotkeyRow.recording(_:in:)`).
package enum HotkeyRecording: Equatable, Sendable {
    /// The hotkeys with the press recorded on the row; they can all be registered.
    case accepted(HotkeySettings)
    /// The press cannot be the row's hotkey; the message says why.
    case refused(String)
    /// Esc alone: the row keeps its hotkey.
    case cancelled
}
