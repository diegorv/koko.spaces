import KokoPlatform

/// Counts the desk-change posts, and records each in a shared order when given one.
@MainActor
final class FakeDeskChangeNotifier: DeskChangeNotifier {
    private let log: CallLog?
    private(set) var postCount = 0

    init(log: CallLog? = nil) {
        self.log = log
    }

    func post() {
        postCount += 1
        log?.record(.deskChangePosted)
    }
}
