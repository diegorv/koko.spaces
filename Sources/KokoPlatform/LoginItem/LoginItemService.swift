import enum KokoCore.LoginItemStatus

/// The seam to koko's login item (SW-15). The live implementation asks macOS
/// through `SMAppService`; a fake keeps the status in memory and counts calls.
@MainActor
package protocol LoginItemService: AnyObject {
    /// What macOS reports right now.
    var status: LoginItemStatus { get }
    /// Asks macOS to start koko at login. macOS may settle on
    /// `requiresApproval` instead of `enabled`; read `status` afterwards.
    func register() throws
    /// Asks macOS to stop starting koko at login.
    func unregister() throws
    /// Opens System Settings at the Login Items pane.
    func openLoginItemsSettings()
}
