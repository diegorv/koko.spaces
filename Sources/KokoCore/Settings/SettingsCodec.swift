import Foundation

/// The user settings as JSON (SW-32, SW-35): pretty-printed with sorted keys,
/// with a top-level `schemaVersion` that is read first and migrated step by
/// step up to the current version.
package enum SettingsCodec {
    /// One migration step: turns the JSON object of one schema version into
    /// that of the next. Pure, so it is tested like the reducer.
    package typealias Migration = @Sendable ([String: Any]) throws -> [String: Any]

    /// Step `n` turns version `n + 1` into version `n + 2`. Version 1 has no
    /// step before it.
    package static let migrations: [Migration] = []

    /// The version this build writes: one more than the number of steps.
    package static var currentSchemaVersion: Int { migrations.count + 1 }

    package static func encode(_ settings: UserSettings) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(settings)
    }

    /// Decodes the settings. A version older than the current one goes
    /// through every step after it first; a version below 1 or newer than
    /// the last step reaches is undecodable. Unknown fields are ignored, and
    /// a missing field takes its built-in value.
    package static func decode(_ data: Data, migrations: [Migration] = migrations) throws -> UserSettings {
        try decodeReportingHotkeys(data, migrations: migrations).settings
    }

    /// `decode`, with the error that made the settings hold the default
    /// hotkeys: a `hotkeys` entry that does not decode (an unknown modifier
    /// name, a key that is not one character) leaves the rest of the file
    /// readable. Likewise the error that made them hold no variants. Each
    /// error is nil when its entry decodes or is missing.
    package static func decodeReportingHotkeys(_ data: Data, migrations: [Migration] = migrations) throws -> (
        settings: UserSettings, hotkeysError: (any Error)?, variantsError: (any Error)?
    ) {
        struct Header: Decodable {
            let schemaVersion: Int
        }
        let version = try JSONDecoder().decode(Header.self, from: data).schemaVersion
        let current = migrations.count + 1
        guard (1...current).contains(version) else { throw SettingsError.unsupportedSchemaVersion(version) }

        var data = data
        if version < current {
            guard var object = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                throw SettingsError.notAnObject
            }
            for migrate in migrations[(version - 1)...] {
                object = try migrate(object)
            }
            object["schemaVersion"] = current
            data = try JSONSerialization.data(withJSONObject: object)
        }
        let settings = try JSONDecoder().decode(UserSettings.self, from: data)
        // `UserSettings` drops such an entry; decoding it alone again gives the reason.
        struct Hotkeys: Decodable {
            let hotkeys: HotkeySettings?
        }
        struct Variants: Decodable {
            let variants: [Int: [VariantDefinition]]?
        }
        func reason(_ decode: () throws -> Void) -> (any Error)? {
            do {
                try decode()
                return nil
            } catch {
                return error
            }
        }
        return (
            settings, reason { _ = try JSONDecoder().decode(Hotkeys.self, from: data) },
            reason { _ = try JSONDecoder().decode(Variants.self, from: data) }
        )
    }
}
