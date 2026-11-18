/// One registered hotkey, kept by its owner until it unregisters it.
@MainActor
package protocol HotkeyRegistration: AnyObject {
    func unregister()
}
