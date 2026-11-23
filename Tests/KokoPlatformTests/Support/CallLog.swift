/// One order shared by several fakes, so a test can check which of their
/// calls came first.
@MainActor
final class CallLog {
    enum Call: Equatable {
        case stateWritten
        case snapshotWritten
        case deskChangePosted
        case quitReturned
        case replied
    }

    private(set) var calls: [Call] = []

    func record(_ call: Call) {
        calls.append(call)
    }
}
