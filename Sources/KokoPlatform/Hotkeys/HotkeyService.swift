import Observation

// Scoped imports: a plain `import KokoCore` brings in the core's `Observation`
// type, which shadows the Observation module that `@Observable` expands into.
import struct KokoCore.HotkeyBinding
import struct KokoCore.KeyCombination

/// The bindings table's hotkeys, system-wide (SW-8). A service, so they exist
/// only while koko is trusted: every binding registers on the grant and
/// unregisters on revocation. A press sends the binding's event to the
/// Engine, and the key never reaches the focused app.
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
    @ObservationIgnored private var registrations: [any HotkeyRegistration] = []

    package init(registry: any HotkeyRegistry, bindings: [HotkeyBinding]) {
        self.registry = registry
        self.bindings = bindings
    }

    package func start() {
        var refused: [KeyCombination] = []
        for binding in bindings {
            // The registry logs why a registration failed.
            guard let hotkey = Hotkey(binding.keys),
                let registration = try? registry.register(
                    hotkey,
                    onPress: { [weak self] in
                        self?.engine?.send(binding.event)
                    })
            else {
                refused.append(binding.keys)
                continue
            }
            registrations.append(registration)
        }
        unavailable = refused
    }

    package func stop() {
        for registration in registrations { registration.unregister() }
        registrations = []
        unavailable = []
    }
}
