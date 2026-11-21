import Observation

// Scoped imports: a plain `import KokoCore` brings in the core's `Observation`
// type, which shadows the Observation module that `@Observable` expands into.
import struct KokoCore.HotkeyBinding
import struct KokoCore.KeyCombination
import struct KokoCore.NamePromptModel

/// The bindings table's hotkeys, system-wide (SW-8). A service, so they exist
/// only while koko is trusted: every binding registers on the grant and
/// unregisters on revocation. A press sends the binding's event to the
/// Engine, and the key never reaches the focused app.
///
/// The build-mode bindings (Esc) are registered only while the Engine's desk
/// is being built, since a registered key is taken from every app, and not
/// while the name prompt is open, for a new workspace, a rename, a
/// template's name or a template's new name, so the prompt receives Esc itself.
@MainActor
@Observable
package final class HotkeyService: Service {
    /// The bindings that failed to register on the last start, in table
    /// order; empty while stopped. The menu shows each as a disabled row.
    package private(set) var unavailable: [KeyCombination] = []

    /// Set by the composition root once the Engine exists; the Engine owns this service.
    @ObservationIgnored package weak var engine: Engine?
    @ObservationIgnored private let registry: any HotkeyRegistry
    @ObservationIgnored private let bindings: [HotkeyBinding]
    @ObservationIgnored private let buildModeBindings: [HotkeyBinding]
    @ObservationIgnored private var registrations: [any HotkeyRegistration] = []
    /// The build-mode bindings that registered; nil while they are off.
    @ObservationIgnored private var buildModeRegistrations: [any HotkeyRegistration]?
    /// Follows the desk view and every name prompt; stored and cancelled on `stop()` (SW-11).
    @ObservationIgnored private var watching: Task<Void, Never>?

    package init(registry: any HotkeyRegistry, bindings: [HotkeyBinding], buildModeBindings: [HotkeyBinding] = []) {
        self.registry = registry
        self.bindings = bindings
        self.buildModeBindings = buildModeBindings
    }

    package func start() {
        var refused: [KeyCombination] = []
        for binding in bindings {
            guard let registration = register(binding) else {
                refused.append(binding.keys)
                continue
            }
            registrations.append(registration)
        }
        unavailable = refused
        guard watching == nil, let engine else { return }
        let isBuilding = Observations { @MainActor [weak engine] in
            // The prompt as it is drawn, so a rename whose workspace is gone keeps nothing off.
            engine.map {
                $0.state.desk.view == .building
                    && NamePromptModel(
                        $0.state, renaming: $0.renaming, isNamingTemplate: $0.isNamingTemplate,
                        renamingTemplate: $0.renamingTemplate) == nil
            } ?? false
        }
        watching = Task { [weak self] in
            for await isBuilding in isBuilding {
                self?.setBuildModeBindings(isBuilding)
            }
        }
    }

    package func stop() {
        watching?.cancel()
        watching = nil
        setBuildModeBindings(false)
        for registration in registrations { registration.unregister() }
        registrations = []
        unavailable = []
    }

    /// Registers the build-mode bindings on the way into build mode and
    /// unregisters them on the way out; the same state twice does nothing.
    private func setBuildModeBindings(_ isOn: Bool) {
        if isOn {
            guard buildModeRegistrations == nil else { return }
            buildModeRegistrations = buildModeBindings.compactMap(register)
        } else {
            for registration in buildModeRegistrations ?? [] { registration.unregister() }
            buildModeRegistrations = nil
        }
    }

    /// The registration that sends `binding`'s event on every press; nil
    /// when it failed, which the registry logs.
    private func register(_ binding: HotkeyBinding) -> (any HotkeyRegistration)? {
        guard let hotkey = Hotkey(binding.keys) else { return nil }
        return try? registry.register(hotkey) { [weak self] in
            self?.engine?.send(binding.event)
        }
    }
}
