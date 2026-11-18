import AppKit
import KokoPlatform
import Testing

@MainActor
struct LiveTrustSourceTests {
    /// Stands in for `AXIsProcessTrusted`: counts reads and answers `isTrusted`.
    private final class Reader {
        var isTrusted: Bool
        private(set) var reads = 0

        init(isTrusted: Bool) {
            self.isTrusted = isTrusted
        }

        func read() -> Bool {
            reads += 1
            return isTrusted
        }
    }

    private let scheduler = FakeScheduler()
    private let systemCenter = FakeSystemNotificationCenter()
    /// A private centre, so no real activation reaches the test.
    private let appCenter = NotificationCenter()

    private func makeSource(_ reader: Reader) -> LiveTrustSource {
        LiveTrustSource(
            readTrust: reader.read, scheduler: scheduler, systemCenter: systemCenter, appCenter: appCenter)
    }

    @Test func `trust is read once at start and reported`() {
        let reader = Reader(isTrusted: true)
        let source = makeSource(reader)
        var reported: [Bool] = []

        source.start { reported.append($0) }

        #expect(reader.reads == 1)
        #expect(reported == [true])
    }

    @Test func `the poll reads every second while untrusted and stops once trusted`() {
        let reader = Reader(isTrusted: false)
        let source = makeSource(reader)
        var reported: [Bool] = []
        source.start { reported.append($0) }

        scheduler.advance(by: .milliseconds(999))
        #expect(reader.reads == 1)
        scheduler.advance(by: .milliseconds(1))
        #expect(reader.reads == 2)
        scheduler.advance(by: .seconds(1))
        #expect(reader.reads == 3)

        reader.isTrusted = true
        scheduler.advance(by: .seconds(1))
        #expect(reader.reads == 4)
        #expect(reported == [false, true])

        scheduler.advance(by: .seconds(10))
        #expect(reader.reads == 4)
    }

    @Test func `no poll runs while trusted`() {
        let reader = Reader(isTrusted: true)
        let source = makeSource(reader)
        source.start { _ in }

        scheduler.advance(by: .seconds(10))

        #expect(reader.reads == 1)
    }

    @Test func `a system notification leads to exactly one re-read 250 ms later`() {
        let reader = Reader(isTrusted: true)
        let source = makeSource(reader)
        source.start { _ in }

        systemCenter.post(LiveTrustSource.systemNotification)
        #expect(reader.reads == 1)
        scheduler.advance(by: .milliseconds(249))
        #expect(reader.reads == 1)
        scheduler.advance(by: .milliseconds(1))
        #expect(reader.reads == 2)
        scheduler.advance(by: .seconds(10))
        #expect(reader.reads == 2)
    }

    @Test func `a revocation seen after the notification is reported and the poll starts again`() {
        let reader = Reader(isTrusted: true)
        let source = makeSource(reader)
        var reported: [Bool] = []
        source.start { reported.append($0) }

        reader.isTrusted = false
        systemCenter.post(LiveTrustSource.systemNotification)
        scheduler.advance(by: .milliseconds(250))
        #expect(reported == [true, false])
        #expect(reader.reads == 2)

        scheduler.advance(by: .seconds(1))
        #expect(reader.reads == 3)
    }

    @Test func `becoming active re-reads at once`() {
        let reader = Reader(isTrusted: false)
        let source = makeSource(reader)
        var reported: [Bool] = []
        source.start { reported.append($0) }

        reader.isTrusted = true
        appCenter.post(name: NSApplication.didBecomeActiveNotification, object: nil)

        #expect(reader.reads == 2)
        #expect(reported == [false, true])
    }

    @Test func `an unchanged reading is not reported again`() {
        let reader = Reader(isTrusted: false)
        let source = makeSource(reader)
        var reported: [Bool] = []
        source.start { reported.append($0) }

        scheduler.advance(by: .seconds(3))
        appCenter.post(name: NSApplication.didBecomeActiveNotification, object: nil)

        #expect(reader.reads == 5)
        #expect(reported == [false])
    }
}
