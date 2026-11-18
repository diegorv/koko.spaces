import KokoCore
import Testing

struct ActivatedTests {
    private let terminal = Fixtures.app(
        pid: 501,
        windows: [
            Fixtures.window(11, Frame(x: 40, y: 60, width: 800, height: 500)),
            Fixtures.window(12, Frame(x: 700, y: 300, width: 600, height: 400)),
        ])

    @Test func `activated for a shown member makes it its workspace's most recently focused member`() {
        var state = Fixtures.launchedState(apps: [terminal])

        let effects = state.handle(.activated(pid: 501, focusedWindow: 12))

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(state.workspaces.first?.lastFocused == MemberID(rawValue: 2))

        _ = state.handle(.activated(pid: 501, focusedWindow: 11))
        #expect(state.workspaces.first?.lastFocused == MemberID(rawValue: 1))
    }

    @Test(arguments: [
        (pid: Int32(501), focusedWindow: UInt32?.none),
        (pid: Int32(501), focusedWindow: UInt32?.some(99)),
        (pid: Int32(777), focusedWindow: UInt32?.some(11)),
    ])
    func `activated for a window koko does not track changes nothing`(pid: Int32, focusedWindow: UInt32?) {
        var state = Fixtures.launchedState(apps: [terminal])
        _ = state.handle(.activated(pid: 501, focusedWindow: 12))
        let before = state

        let effects = state.handle(.activated(pid: pid, focusedWindow: focusedWindow))

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(state == before)
    }

    @Test func `activated for a parked member changes nothing`() {
        var state = Fixtures.launchedState(apps: [terminal])
        let key = WindowKey(rawValue: 2)
        state.windows[key]?.visibility = .parked(lastShown: Frame(x: 700, y: 300, width: 600, height: 400))
        let before = state

        _ = state.handle(.activated(pid: 501, focusedWindow: 12))

        #expect(state == before)
    }
}
