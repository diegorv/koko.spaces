/// A part of the shell that exists only while koko is trusted (AX observers,
/// the mouse tap, hotkeys, effect dispatch). The Engine starts every service
/// on the grant and stops it on revocation.
@MainActor
package protocol Service: AnyObject {
    func start()
    func stop()
}
