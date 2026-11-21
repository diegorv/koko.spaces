import Foundation
import KokoCore
import KokoPlatform

/// The `koko` executable: only the I/O around `KokoCommand`. It reads the
/// installed app's `state.json` and never writes it; no socket, and koko
/// need not be running.
@main
enum KokoCLI {
    /// The app's bundle id, which names its Application Support folder. Fixed,
    /// since this binary runs outside the app's bundle when linked onto `PATH`.
    private static let bundleID = "dev.diegorv.koko-spaces"

    @MainActor static func main() {
        let url = LiveRuntimeStateFile(bundleID: bundleID).url
        let outcome = KokoCommand.run(
            arguments: Array(CommandLine.arguments.dropFirst()), stateFilePath: url.path,
            readStateFile: {
                do {
                    return try Data(contentsOf: url)
                } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
                    return nil
                }
            },
            appName: AppDisplayName.of)
        FileHandle.standardOutput.write(Data(outcome.output.utf8))
        FileHandle.standardError.write(Data(outcome.error.utf8))
        exit(outcome.status)
    }
}
