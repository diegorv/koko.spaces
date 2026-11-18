import CoreGraphics
import KokoPlatform
import Testing

struct LiveMouseTapTests {
    private func bit(_ type: CGEventType) -> CGEventMask {
        1 << CGEventMask(type.rawValue)
    }

    @Test func `the event mask holds the left mouse down, dragged and up types and nothing else`() {
        #expect(LiveMouseTap.eventMask == bit(.leftMouseDown) | bit(.leftMouseDragged) | bit(.leftMouseUp))
    }

    @Test(arguments: [CGEventType.keyDown, .keyUp, .flagsChanged])
    func `the event mask holds no keyboard type`(type: CGEventType) {
        #expect(LiveMouseTap.eventMask & bit(type) == 0)
    }
}
