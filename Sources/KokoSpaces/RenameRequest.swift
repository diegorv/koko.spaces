import Observation

// Scoped import: a plain `import KokoCore` brings in the core's `Observation`
// type, which shadows the Observation module that `@Observable` expands into.
import struct KokoCore.WorkspaceID

/// The workspace Rename… in the menu asks a new name for, until the name
/// prompt is confirmed or cancelled. App state, not core state: a rename
/// prompt moves nothing, so the core never needs to know it is open.
@Observable
final class RenameRequest {
    var workspace: WorkspaceID?
}
