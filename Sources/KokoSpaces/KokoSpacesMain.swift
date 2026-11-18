import Foundation
import KokoPlatform

/// The entry point (SW-46): the single-instance check runs before the
/// runtime state or any UI is touched, and only then does the SwiftUI app start.
@main
enum KokoSpacesMain {
    /// The bundle id, with a fallback when koko runs outside its bundle
    /// (`swift run`). The single-instance check and the runtime-state file
    /// share it, so an unbundled copy finds the installed one and hands over
    /// instead of sharing its file.
    static let bundleID = Bundle.main.bundleIdentifier ?? "dev.diegorv.koko-spaces"

    static func main() {
        SingleInstance.launch(detector: LiveInstanceDetector(bundleID: bundleID)) {
            KokoSpacesApp.main()
        }
    }
}
