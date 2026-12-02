import CoreGraphics
import KokoCore
import Testing

struct WindowUnderCursorTests {
    /// The CoreGraphics window list, front to back: a menu-bar extra's
    /// panel at layer 25, Terminal's front window, and a Notes window behind
    /// it that sticks out to the right.
    private static let windowList = [
        WindowListEntry(windowID: 90, pid: 600, layer: 25, bounds: Frame(x: 100, y: 100, width: 200, height: 200)),
        WindowListEntry(windowID: 11, pid: 501, layer: 0, bounds: Frame(x: 40, y: 60, width: 800, height: 500)),
        WindowListEntry(windowID: 21, pid: 502, layer: 0, bounds: Frame(x: 600, y: 200, width: 800, height: 500)),
    ]

    @Test(
        arguments: [
            // Over Terminal and Notes: the front one.
            (CGPoint(x: 700, y: 300), 11),
            // Over the panel and Terminal below it: the panel is not at layer 0.
            (CGPoint(x: 150, y: 150), 11),
            // The bare desktop.
            (CGPoint(x: 1_450, y: 900), nil),
            // Over the part of the background Notes window that Terminal does not cover.
            (CGPoint(x: 1_000, y: 600), 21),
        ] as [(CGPoint, UInt32?)])
    func `the window under the cursor is the topmost layer-0 window containing the point`(
        point: CGPoint, expected: UInt32?
    ) {
        #expect(windowUnderCursor(point, in: Self.windowList)?.windowID == expected)
    }

    /// Two zones sharing the edge at x = 960, front to back: Terminal's
    /// window 11 on the right, Notes' window 21 on the left, and a
    /// menu-bar extra's panel at layer 25 below them, over the desktop.
    private static let halves = [
        WindowListEntry(windowID: 11, pid: 501, layer: 0, bounds: Frame(x: 960, y: 0, width: 960, height: 1_000)),
        WindowListEntry(windowID: 21, pid: 502, layer: 0, bounds: Frame(x: 0, y: 0, width: 960, height: 1_000)),
        WindowListEntry(windowID: 90, pid: 600, layer: 25, bounds: Frame(x: 100, y: 1_100, width: 200, height: 200)),
    ]

    @Test(
        arguments: [
            // Inside Notes, far from its edges.
            (CGPoint(x: 500, y: 500), [21]),
            // 2 points outside Notes' right edge, over Terminal: both, front to back.
            (CGPoint(x: 962, y: 500), [11, 21]),
            // 2 points outside Notes' bottom edge, over the desktop.
            (CGPoint(x: 500, y: 1_002), [21]),
            // 7 points outside Notes' bottom edge: past the margin.
            (CGPoint(x: 500, y: 1_007), []),
            // Inside the panel, which is not at layer 0.
            (CGPoint(x: 150, y: 1_150), []),
        ] as [(CGPoint, [UInt32])])
    func `the windows near the cursor are the layer-0 windows within the resize margin, front to back`(
        point: CGPoint, expected: [UInt32]
    ) {
        #expect(windowsNearCursor(point, in: Self.halves).map(\.windowID) == expected)
    }

    /// The focus border at layer 0 around Terminal's window 11, reaching 3
    /// points outside each edge, then Notes' window 21. The list puts the
    /// border in front of window 11, not below it as koko orders it, so that a
    /// press inside the window reaches the border first.
    private static let bordered = [
        WindowListEntry(windowID: 99, pid: 400, layer: 0, bounds: Frame(x: 957, y: -3, width: 966, height: 1_006)),
        WindowListEntry(windowID: 11, pid: 501, layer: 0, bounds: Frame(x: 960, y: 0, width: 960, height: 1_000)),
        WindowListEntry(windowID: 21, pid: 502, layer: 0, bounds: Frame(x: 0, y: 0, width: 960, height: 1_000)),
    ]

    @Test func `a skipped window in front of the outlined window is passed over`() {
        #expect(windowUnderCursor(CGPoint(x: 1_400, y: 500), in: Self.bordered, skipping: [99])?.windowID == 11)
    }

    @Test func `a press in the ring just outside the outlined window's edge still finds it as a resize candidate`() {
        // 2 points right of Terminal's right edge, inside the border's ring.
        #expect(windowsNearCursor(CGPoint(x: 1_922, y: 500), in: Self.bordered, skipping: [99]).map(\.windowID) == [11])
    }
}
