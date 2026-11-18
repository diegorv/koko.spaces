import KokoPlatform

/// Records every start and stop it receives.
@MainActor
final class FakeService: Service {
    enum Call: Equatable {
        case start
        case stop
    }

    private(set) var calls: [Call] = []

    func start() {
        calls.append(.start)
    }

    func stop() {
        calls.append(.stop)
    }
}
