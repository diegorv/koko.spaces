import Foundation
import KokoCore
import os

/// `settings.json` next to `state.json`, in the folder named after the bundle
/// id in Application Support (SW-32, SW-34). Read once at launch, so a change
/// made outside koko needs a relaunch; koko writes it on each template or
/// Settings window change, keeping what the file holds then apart from the
/// fields the change touched.
package struct LiveSettingsFile: Sendable {
    private static let logger = Logger(subsystem: "dev.diegorv.koko-spaces", category: "settings")

    package let url: URL
    /// Where an undecodable file is kept.
    package var badURL: URL { url.appendingPathExtension("bad") }

    package init(folder: URL) {
        url = folder.appending(path: "settings.json")
    }

    /// The file for `bundleID` in the user's Application Support folder.
    package init(bundleID: String) {
        self.init(folder: URL.applicationSupportDirectory.appending(path: bundleID, directoryHint: .isDirectory))
    }

    /// The settings at launch. Without a file, the `focusBorderColor`,
    /// `focusBorderWidth` and `barTopInset` defaults keys are read through
    /// `defaultsValue` (nil for an absent key) and copied into a new file, so
    /// they are never read again (ADR-0009). A file that cannot be read or
    /// decoded is set aside under the `.bad` name and the built-in settings
    /// are written in its place. Hotkeys that do not decode, or cannot all be
    /// used, are replaced by the default hotkeys as a whole, with a log line
    /// saying why; the rest of the file is read, and the file keeps them, so
    /// the hand edit can be fixed. Variants that do not decode are ignored
    /// with a log line; koko's next variant write replaces them.
    /// Synchronous: the composition root needs the values before it builds
    /// anything, and the file is small.
    package func load(readingDefaults defaultsValue: (String) -> Any?) -> UserSettings {
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            let settings = UserSettings(
                defaultsFocusBorderColor: defaultsValue("focusBorderColor"),
                defaultsFocusBorderWidth: defaultsValue("focusBorderWidth"),
                defaultsBarTopInset: defaultsValue("barTopInset"))
            write(settings)
            return settings
        } catch {
            return setAside(error)
        }
        var settings: UserSettings
        do {
            let decoded = try SettingsCodec.decodeReportingHotkeys(data)
            settings = decoded.settings
            if let error = decoded.hotkeysError {
                // A decoding error names the entry and the value at fault, never a path.
                Self.logger.error(
                    "hotkeys in settings unreadable, using the defaults: \(String(describing: error), privacy: .public)"
                )
            }
            if let error = decoded.variantsError {
                Self.logger.error(
                    "variants in settings unreadable, ignored: \(String(describing: error), privacy: .public)")
            }
        } catch {
            return setAside(error)
        }
        if let problem = settings.hotkeys.problem {
            let reason =
                switch problem {
                case .unbindableKey(let keys): "\(keys.name) uses a key koko cannot bind"
                case .noModifier(let keys): "\(keys.name) has no modifier but shift"
                case .commandOnly(let keys): "\(keys.name) has no modifier but command"
                case .boundTwice(let keys): "\(keys.name) is bound twice"
                }
            Self.logger.error("hotkeys in settings unusable, using the defaults: \(reason, privacy: .public)")
            settings.hotkeys = HotkeySettings()
        }
        return settings
    }

    /// Writes koko's value of `fields` atomically, off the caller's actor
    /// (SW-45). Every other entry is what the file holds now, so a hand edit
    /// made since launch survives (keys koko does not know are still dropped,
    /// and hotkeys that do not decode are written as the default hotkeys);
    /// a file that cannot be read or decoded gets `settings` whole. A
    /// failure is logged and koko runs on with `settings`.
    @concurrent package func save(_ settings: UserSettings, fields: Set<SettingsField>) async {
        guard let data = try? Data(contentsOf: url), var onDisk = try? SettingsCodec.decode(data) else {
            write(settings)
            return
        }
        onDisk.take(fields, from: settings)
        write(onDisk)
    }

    /// Keeps the file's bytes under the `.bad` name, replacing an older copy,
    /// and writes the built-in settings in its place. When the move fails the
    /// file is left untouched, so its bytes survive and the next launch tries again.
    private func setAside(_ error: any Error) -> UserSettings {
        Self.log("settings unreadable, set aside", error)
        let files = FileManager.default
        do {
            if files.fileExists(atPath: badURL.path) { try files.removeItem(at: badURL) }
            try files.moveItem(at: url, to: badURL)
        } catch {
            Self.log("settings not set aside", error)
            return UserSettings()
        }
        let settings = UserSettings()
        write(settings)
        return settings
    }

    /// Writes atomically (SW-33). A failure is logged and koko runs on with
    /// `settings` (SW-27); the next launch tries again.
    private func write(_ settings: UserSettings) {
        do {
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try SettingsCodec.encode(settings).write(to: url, options: .atomic)
        } catch {
            Self.log("settings not written", error)
        }
    }

    /// The error's type and code are public; its text may hold a path, so it stays private (SW-28).
    private static func log(_ message: String, _ error: any Error) {
        let type = String(describing: Swift.type(of: error))
        let code = (error as NSError).code
        logger.error(
            "\(message, privacy: .public): \(type, privacy: .public) \(code, privacy: .public) \(error, privacy: .private)"
        )
    }
}
