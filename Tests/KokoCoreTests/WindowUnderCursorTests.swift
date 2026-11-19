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
}
