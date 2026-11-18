/// The seam through which the Engine shows a short message that fades by
/// itself (SW-15). The live implementation draws a panel; a fake records the text.
@MainActor
package protocol HUD: AnyObject {
    func announce(_ text: String)
}
