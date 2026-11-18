import KokoPlatform

/// Sends whatever mouse events a test tells it to, while it is started.
@MainActor
final class FakeMouseTap: MouseTap {
    enum Call: Equatable {
        case start
        case stop
    }

    private(set) var calls: [Call] = []
    /// When set, `start` fails as a tap the system refuses.
    var refusesToStart = false
    private var onEvent: (@MainActor (MouseEvent) -> Void)?

    var isListening: Bool { onEvent != nil }

    func start(onEvent: @escaping @MainActor (MouseEvent) -> Void) throws(MouseTapError) {
        calls.append(.start)
        if refusesToStart { throw .cannotCreate }
        self.onEvent = onEvent
    }

    func stop() {
        calls.append(.stop)
        onEvent = nil
    }

    /// Sends `events` in order; nothing is sent while the tap is stopped.
    func send(_ events: MouseEvent...) {
        for event in events { onEvent?(event) }
    }
}
