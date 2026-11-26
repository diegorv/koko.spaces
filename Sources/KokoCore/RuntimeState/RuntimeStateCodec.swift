import Foundation

/// The runtime state as JSON (SW-32, SW-35): pretty-printed with sorted keys,
/// with a top-level `schemaVersion` that is read first and migrated step by
/// step up to the current version.
package enum RuntimeStateCodec {
    /// One migration step: turns the JSON object of one schema version into
    /// that of the next. Pure, so it is tested like the reducer.
    package typealias Migration = @Sendable ([String: Any]) throws -> [String: Any]

    /// Step `n` turns version `n + 1` into version `n + 2`. Version 1 has no
    /// step before it.
    ///
    /// 1 → 2 converts nothing: by owner decision (ADR-0010) an MVP 02 file,
    /// whose desk has one active workspace, is refused, set aside as
    /// `state.json.bad`, and koko starts from zero.
    ///
    /// 2 → 3 converts nothing either: a file of MVP 03 Issues 02 to 11, with
    /// a zone layout per display in each arrangement, is refused the same
    /// way (owner, 2026-11-21); each arrangement now has one layout.
    ///
    /// 3 → 4 converts nothing either: a file with one set of arrangements
    /// per workspace and no variants is refused the same way (owner,
    /// 2026-11-22); each workspace now keeps `variants` and `activeVariant`.
    ///
    /// 4 → 5 converts nothing either: a file from before accordion zones is
    /// refused the same way (owner, 2026-11-22, no compatibility); a zone
    /// may now carry `accordion`.
    ///
    /// 5 → 6 converts nothing either: a file from before seats is refused
    /// the same way (owner, 2026-11-22, no compatibility); each arrangement
    /// now keeps `seats`.
    package static let migrations: [Migration] = [
        { _ in throw RuntimeStateError.unsupportedSchemaVersion(1) },
        { _ in throw RuntimeStateError.unsupportedSchemaVersion(2) },
        { _ in throw RuntimeStateError.unsupportedSchemaVersion(3) },
        { _ in throw RuntimeStateError.unsupportedSchemaVersion(4) },
        { _ in throw RuntimeStateError.unsupportedSchemaVersion(5) },
    ]

    /// The version this build writes: one more than the number of steps.
    package static var currentSchemaVersion: Int { migrations.count + 1 }

    /// Optional schema-6 metadata alongside the state. The desired definitions and their owners are
    /// already represented by the workspaces and display configuration in these same atomic bytes.
    private struct MirrorHeader: Codable {
        var variantMirrorIntent: VariantMirrorIntent?
    }

    private struct Record: Encodable {
        let state: WorkspaceState
        let intent: VariantMirrorIntent?
        func encode(to encoder: Encoder) throws {
            try state.encode(to: encoder)
            try MirrorHeader(variantMirrorIntent: intent).encode(to: encoder)
        }
    }

    package static func variantMirrorIntent(in data: Data) -> VariantMirrorIntent? {
        try? JSONDecoder().decode(MirrorHeader.self, from: data).variantMirrorIntent
    }

    package static func encode(_ state: WorkspaceState, variantMirrorIntent: VariantMirrorIntent? = nil) throws -> Data
    {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(Record(state: state, intent: variantMirrorIntent))
    }

    /// Decodes a runtime state. A version older than the current one goes
    /// through every step after it first; a version below 1 or newer than
    /// the last step reaches is undecodable. Unknown fields are ignored, a
    /// missing optional field decodes to nil, and a missing `desk.previous`,
    /// `desk.returning` or `desk.held` decodes to an empty map.
    package static func decode(_ data: Data, migrations: [Migration] = migrations) throws -> WorkspaceState {
        struct Header: Decodable {
            let schemaVersion: Int
        }
        let version = try JSONDecoder().decode(Header.self, from: data).schemaVersion
        let current = migrations.count + 1
        guard (1...current).contains(version) else { throw RuntimeStateError.unsupportedSchemaVersion(version) }

        var data = data
        if version < current {
            guard var object = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                throw RuntimeStateError.notAnObject
            }
            for migrate in migrations[(version - 1)...] {
                object = try migrate(object)
            }
            object["schemaVersion"] = current
            data = try JSONSerialization.data(withJSONObject: object)
        }
        return try JSONDecoder().decode(WorkspaceState.self, from: data)
    }
}
