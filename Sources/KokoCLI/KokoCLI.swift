import Foundation
import KokoCore
import KokoPlatform

/// The `koko` executable: only the I/O around `KokoCommand`. `koko state`
/// asks the running app over the command socket first and falls back to the
/// installed app's `state.json` and `settings.json`, which it never writes,
/// when koko is not running; `koko ping` asks the running app over the command
/// socket; `koko log` reads the app's event log files and never asks.
@main
enum KokoCLI {
    /// The app's bundle id, which names its Application Support folder. Fixed,
    /// since this binary runs outside the app's bundle when linked onto `PATH`.
    private static let bundleID = "dev.diegorv.koko-spaces"

    @MainActor static func main() {
        let url = LiveRuntimeStateFile(bundleID: bundleID).url
        let settingsURL = LiveSettingsFile(bundleID: bundleID).url
        let client = LiveCommandSocketClient(path: CommandSocketPath(bundleID: bundleID))
        let eventLog = EventLogFile.folder(bundleID: bundleID)
        let outcome = KokoCommand.run(
            arguments: Array(CommandLine.arguments.dropFirst()), stateFilePath: url.path,
            readStateFile: {
                do {
                    return try Data(contentsOf: url)
                } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
                    return nil
                }
            },
            appName: AppDisplayName.of, version: appVersion(),
            ask: { client.send($0) }, eventLogPath: eventLog.path,
            readEventLog: { try EventLogFile.readDayFiles(folder: eventLog) },
            readSettingsFile: { try Data(contentsOf: settingsURL) })
        FileHandle.standardOutput.write(Data(outcome.output.utf8))
        FileHandle.standardError.write(Data(outcome.error.utf8))
        exit(outcome.status)
    }

    /// The version of the app bundle this binary is in. Run through the
    /// `~/.local/bin/koko` link, `Bundle.main` looks beside the link and finds
    /// no Info.plist, so the bundle is found from the executable's real path,
    /// `koko.spaces.app/Contents/MacOS/koko`.
    private static func appVersion() -> AppVersion {
        let app = Bundle.main.executableURL?.resolvingSymlinksInPath()
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return AppVersion(infoDictionary: app.flatMap { Bundle(url: $0) }?.infoDictionary)
    }
}
