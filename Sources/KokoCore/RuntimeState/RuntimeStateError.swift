/// Why a runtime-state file could not be decoded (SW-27).
package enum RuntimeStateError: Error, Equatable {
    /// The file's `schemaVersion` is below 1, newer than this build knows,
    /// or one a migration step refuses.
    case unsupportedSchemaVersion(Int)
    /// The file is JSON, but not an object.
    case notAnObject
}
