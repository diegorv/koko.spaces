import Foundation
import OSLog

/// Runs `tccutil reset Accessibility <bundle id>`, which clears koko's entry
/// so the next grant starts from a clean one.
@MainActor
package final class TCCAccessibilityEntryResetter: AccessibilityEntryResetter {
    private let logger = Logger(subsystem: "dev.diegorv.koko-spaces", category: "setup")
    private let bundleID: String

    package init(bundleID: String) {
        self.bundleID = bundleID
    }

    package func resetEntry() {
        do {
            // Not waited for: the trust source sees the result on its next read (SW-3).
            _ = try Process.run(URL(filePath: "/usr/bin/tccutil"), arguments: ["reset", "Accessibility", bundleID])
            logger.notice("reset the Accessibility entry")
        } catch {
            logger.error("tccutil could not run: \(error.localizedDescription, privacy: .public)")
        }
    }
}
