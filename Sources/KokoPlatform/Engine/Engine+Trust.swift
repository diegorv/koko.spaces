import KokoCore
import os

extension Engine {
    /// The HUD tip shown when the permission is granted while koko runs (story 12).
    package static let grantTip = "Drag a window to see zones. Hold ⇧ to place it freely."

    private static let trustLogger = Logger(subsystem: "dev.diegorv.koko-spaces", category: "trust")

    /// Handles one trust reading: services start on the untrusted-to-trusted
    /// edge and stop on the reverse edge; the same reading twice does nothing.
    /// The first trusted reading also starts the launch, so no window is read
    /// before the grant.
    func trustRead(_ isTrusted: Bool) {
        let isFirstReading = !hasReadTrust
        hasReadTrust = true
        guard isTrusted != (trust == .trusted) else { return }
        if isTrusted {
            trust = .trusted
            Self.trustLogger.notice("Accessibility granted; services start")
            for service in services { service.start() }
            startWindowListCheck()
            // Launching already trusted is not a grant, so it shows no tip.
            if !isFirstReading { hud.announce(Self.grantTip) }
            launchOnce()
        } else {
            trust = .revoked
            Self.trustLogger.notice("Accessibility revoked; services stop")
            for service in services { service.stop() }
            stopWindowListCheck()
        }
    }
}
