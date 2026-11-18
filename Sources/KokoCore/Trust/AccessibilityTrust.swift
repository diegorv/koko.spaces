/// Whether koko holds the Accessibility permission, as the trust source last
/// read it. The menu and the setup window are drawn from it.
package enum AccessibilityTrust: Equatable, Sendable {
    /// Not trusted, and not trusted at any point since launch.
    case untrusted
    /// Not trusted any more: the permission was revoked while koko ran, so
    /// windows stay where they are until it is granted again (story 10).
    case revoked
    case trusted
}
