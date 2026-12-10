import Foundation
import KokoCore

/// Reading, preparing or encoding a settings update failed before atomic replacement was attempted.
struct SettingsWritePreparationFailure: Error {
    let cause: any Error
}

/// `settings.json` next to `state.json`, in the folder named after the bundle
/// id in Application Support (SW-32, SW-34). Read once at launch, so a change
/// made outside koko needs a relaunch; koko writes it on each template or
/// Settings window change, keeping what the file holds then apart from the
/// fields the change touched.
package struct LiveSettingsFile: Sendable {
    package let url: URL
    /// Where an undecodable file is kept.
    package var badURL: URL { url.appendingPathExtension("bad") }
    /// Where the `settings` lines go; the default writes the unified log only.
    private let eventLog: EventLog

    package init(folder: URL, eventLog: EventLog = EventLog(.settings)) {
        url = folder.appending(path: "settings.json")
        self.eventLog = eventLog
    }

    /// The file for `bundleID` in the user's Application Support folder.
    package init(bundleID: String, eventLog: EventLog = EventLog(.settings)) {
        self.init(
            folder: URL.applicationSupportDirectory.appending(path: bundleID, directoryHint: .isDirectory),
            eventLog: eventLog)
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
    /// with a log line; koko's next variant write replaces them. A file read
    /// writes a line with what it held, and a missing one a line saying so.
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
            eventLog.log("settings.json missing; created from the defaults")
            write(settings)
            return settings
        } catch {
            return setAside(error)
        }
        var settings: UserSettings
        do {
            let decoded = try SettingsCodec.decodeReportingHotkeys(data)
            settings = decoded.settings
            // A decoding error names the entry and the value at fault, never a
            // path; its text stays private all the same, as every error's does.
            if let error = decoded.hotkeysError {
                eventLog.log(
                    level: .error, "hotkeys in settings unreadable, using the defaults:",
                    private: String(describing: error), separator: " ")
            }
            if let error = decoded.variantsError {
                eventLog.log(
                    level: .error, "variants in settings unreadable, ignored:", private: String(describing: error),
                    separator: " ")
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
            eventLog.log(level: .error, "hotkeys in settings unusable, using the defaults: \(reason)")
            settings.hotkeys = HotkeySettings()
        }
        eventLog.log(
            "settings.json loaded: profiles \(settings.profiles.count), app rules \(settings.appRules.count),"
                + " variant definitions \(settings.variants.values.map(\.count).reduce(0, +)),"
                + " templates \(settings.templates.count),"
                + " hotkeys \(settings.hotkeys == HotkeySettings() ? "default" : "custom"),"
                + " fillFrameTolerance \(settings.fillFrameTolerance),"
                + " restoreBurstSeconds \(settings.restoreBurstSeconds),"
                + " restoreBurstGapSeconds \(settings.restoreBurstGapSeconds),"
                + " restoreBurstStartSeconds \(settings.restoreBurstStartSeconds)")
        return settings
    }

    /// Writes koko's value of `fields` atomically, off the caller's actor
    /// (SW-45). Every other entry is what the file holds now, so a hand edit
    /// made since launch survives (keys koko does not know are still dropped,
    /// and invalid hotkeys take the defaults). A missing or undecodable file
    /// gets the supplied settings. Other read errors, along with directory or
    /// encoding failures, are reported before the atomic write begins.
    @concurrent package func save(_ settings: UserSettings, fields: Set<SettingsField>) async throws {
        let bytes: Data
        do {
            var output = settings
            do {
                let existing = try Data(contentsOf: url)
                if var onDisk = try? SettingsCodec.decode(existing) {
                    onDisk.take(fields, from: settings)
                    output = onDisk
                }
            } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
                // The Engine supplies the last safe variant projection for a whole-file write.
            }
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            bytes = try SettingsCodec.encode(output)
        } catch {
            throw SettingsWritePreparationFailure(cause: error)
        }
        // Through a symbolic link, so a file kept elsewhere and linked here stays linked.
        try bytes.write(to: url.resolvingSymlinksInPath(), options: .atomic)
    }

    /// Re-read a write whose result is uncertain before the runtime file can supersede its durable intent.
    @concurrent package func readVariantMirror() async throws -> (
        definitions: [Int: [VariantDefinition]], receipt: UUID?
    ) {
        let decoded = try SettingsCodec.decodeReportingHotkeys(Data(contentsOf: url))
        if let error = decoded.variantsError { throw error }
        return (decoded.settings.variants, decoded.settings.variantMirrorReceipt)
    }

    /// Each conflict keeps its own exact pair of files. Partial copies remain available if the second copy fails.
    @concurrent package func archiveVariantFiles() async throws -> URL {
        let folder = url.deletingLastPathComponent()
        let archive = folder.appending(path: "variant-recovery").appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: archive, withIntermediateDirectories: true)
        for source in [folder.appending(path: "state.json"), url] {
            let bytes = try Data(contentsOf: source)
            let target = archive.appending(path: source.lastPathComponent)
            try bytes.write(to: target, options: .atomic)
            guard try Data(contentsOf: target) == bytes else { throw CocoaError(.fileWriteUnknown) }
        }
        return archive
    }

    /// Keeps the file's bytes under the `.bad` name, replacing an older copy,
    /// and writes the built-in settings in its place. When the move fails the
    /// file is left untouched, so its bytes survive and the next launch tries again.
    private func setAside(_ error: any Error) -> UserSettings {
        eventLog.logError("settings unreadable, set aside", error)
        let files = FileManager.default
        do {
            if files.fileExists(atPath: badURL.path) { try files.removeItem(at: badURL) }
            try files.moveItem(at: url, to: badURL)
        } catch {
            eventLog.logError("settings not set aside", error)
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
            eventLog.logError("settings not written", error)
        }
    }
}
