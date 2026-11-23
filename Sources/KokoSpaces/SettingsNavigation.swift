import Observation

// Scoped import: a plain `import KokoCore` brings in the core's `Observation`
// type, which shadows the Observation module that `@Observable` expands into.
import struct KokoCore.SettingsWindowModel

/// The Settings window's shown page, kept by its controller so the status
/// menu can open the window on a page (the unavailable hotkeys row opens
/// Hotkeys).
@Observable
final class SettingsNavigation {
    var page: SettingsWindowModel.Page = .general
}
