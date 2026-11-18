import KokoPlatform

/// Records every registration and unregistration, refuses the hotkeys a test
/// gives a status for, and presses a registered hotkey on a test's command.
@MainActor
final class FakeHotkeyRegistry: HotkeyRegistry {
    enum Call: Equatable {
        case register(Hotkey)
        case unregister(Hotkey)
    }

    private final class Registration: HotkeyRegistration {
        let hotkey: Hotkey
        weak var registry: FakeHotkeyRegistry?

        init(hotkey: Hotkey, registry: FakeHotkeyRegistry) {
            self.hotkey = hotkey
            self.registry = registry
        }

        func unregister() {
            registry?.calls.append(.unregister(hotkey))
            registry?.handlers[hotkey] = nil
        }
    }

    private(set) var calls: [Call] = []
    /// The `OSStatus` each refused hotkey's registration fails with.
    var refusals: [Hotkey: Int32] = [:]
    private var handlers: [Hotkey: @MainActor () -> Void] = [:]

    /// The hotkeys registered now.
    var registered: Set<Hotkey> { Set(handlers.keys) }

    func register(_ hotkey: Hotkey, onPress: @escaping @MainActor () -> Void) throws(HotkeyError)
        -> any HotkeyRegistration
    {
        calls.append(.register(hotkey))
        if let status = refusals[hotkey] { throw .registrationFailed(status: status) }
        handlers[hotkey] = onPress
        return Registration(hotkey: hotkey, registry: self)
    }

    /// Presses `hotkey`, as the user would; nothing happens unless it is registered.
    func press(_ hotkey: Hotkey) {
        handlers[hotkey]?()
    }
}
