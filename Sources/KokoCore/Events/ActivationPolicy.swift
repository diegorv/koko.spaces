/// An app's activation policy as macOS reports it. Only regular apps (the ones
/// with a Dock icon) have managed windows.
package enum ActivationPolicy: Equatable, Sendable {
    case regular
    case accessory
    case prohibited
}
