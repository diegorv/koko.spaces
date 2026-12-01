import Observation
import os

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
/// The table follows the Engine's settings: new hotkeys unregister the old
/// table and register the new one, the same path as a grant, so they apply
/// without a relaunch. While a Settings row records a hotkey nothing is
/// registered, Esc included, so the press reaches the row and switches nothing.
///
/// The build-mode bindings (Esc) are registered only while the Engine's desk
/// is being built, since a registered key is taken from every app, and not
/// while the name prompt is open, for a new workspace, a rename, a
/// template's name, a template's new name, a new variant's name or a
/// variant's new name, so the prompt receives Esc itself.
@MainActor
@Observable
package final class HotkeyService: Service {
    /// What the service should hold registered, read from the Engine.
    private struct Wanted {
        /// The bindings table; empty while a row records.
        var bindings: [HotkeyBinding]
        var isBuildModeOn: Bool
        var isRecording: Bool
    }

    /// The bindings that failed to register when the table was last
    /// registered, in table order; empty while stopped, and kept while a row
    /// records. The menu and the Settings window show each as unavailable.
    package private(set) var unavailable: [KeyCombination] = []

    /// Set by the composition root once the Engine exists; the Engine owns this service.
    @ObservationIgnored package weak var engine: Engine?
    @ObservationIgnored private let registry: any HotkeyRegistry
    @ObservationIgnored private let buildModeBindings: [HotkeyBinding]
    /// The table `registrations` was registered from; empty while stopped.
    @ObservationIgnored private var registeredBindings: [HotkeyBinding] = []
    @ObservationIgnored private var registrations: [any HotkeyRegistration] = []
    /// The build-mode bindings that registered; nil while they are off.
    @ObservationIgnored private var buildModeRegistrations: [any HotkeyRegistration]?
    /// Follows the settings' hotkeys, a recording row, the desk view and
    /// every name prompt; stored and cancelled on `stop()` (SW-11).
    @ObservationIgnored private var watching: Task<Void, Never>?

    package init(registry: any HotkeyRegistry, buildModeBindings: [HotkeyBinding] = []) {
        self.registry = registry
        self.buildModeBindings = buildModeBindings
    }

    package func start() {
        guard let engine else { return }
        apply(Self.wanted(of: engine))
        guard watching == nil else { return }
        let wanted = Observations { @MainActor [weak engine] in engine.map(Self.wanted(of:)) }
        watching = Task { [weak self] in
            for await wanted in wanted {
                // A value that arrives after `stop()` registers nothing while untrusted.
                guard !Task.isCancelled else { return }
                if let wanted { self?.apply(wanted) }
            }
        }
    }

    package func stop() {
        watching?.cancel()
        watching = nil
        setBuildModeBindings(false)
        unregisterBindings()
        unavailable = []
    }

    private static func wanted(of engine: Engine) -> Wanted {
        let isRecording = engine.isRecordingHotkey
        // The prompt as it is drawn, so a rename whose workspace is gone keeps nothing off.
        let isBuilding =
            engine.state.desk.view == .building
            && NamePromptModel(
                engine.state, renaming: engine.renaming, isNamingTemplate: engine.isNamingTemplate,
                renamingTemplate: engine.renamingTemplate, isNamingVariant: engine.isNamingVariant,
                renamingVariant: engine.renamingVariant) == nil
        return Wanted(
            bindings: isRecording ? [] : engine.settings.hotkeys.bindings, isBuildModeOn: isBuilding && !isRecording,
            isRecording: isRecording)
    }

    /// Registers the table `wanted` names when it differs from the one
    /// registered, and turns the build-mode bindings on or off; the same
    /// value twice does nothing.
    private func apply(_ wanted: Wanted) {
        if wanted.bindings != registeredBindings {
            unregisterBindings()
            var refused: [KeyCombination] = []
            for binding in wanted.bindings {
                guard let registration = register(binding) else {
                    refused.append(binding.keys)
                    continue
                }
                registrations.append(registration)
            }
            registeredBindings = wanted.bindings
            if !wanted.isRecording { unavailable = refused }
        }
        setBuildModeBindings(wanted.isBuildModeOn)
    }

    private func unregisterBindings() {
        for registration in registrations { registration.unregister() }
        registrations = []
        registeredBindings = []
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
            let engine = self?.engine
            engine?.eventLog.log(EventLogLine.hotkey(binding.event))
            engine?.send(binding.event)
        }
    }
}
