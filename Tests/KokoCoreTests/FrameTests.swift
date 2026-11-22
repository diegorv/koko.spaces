import KokoCore
import Testing

struct FrameTests {

    /// The visible frame of a laptop display with the menu bar taken off.
    private static let visible = Frame(x: 0, y: 33, width: 1728, height: 1084)

    @Test(arguments: [
        (inset: 0.0, expected: Frame(x: 0, y: 33, width: 1728, height: 1084)),
        (inset: 54.0, expected: Frame(x: 0, y: 87, width: 1728, height: 1030)),
        (inset: 5000.0, expected: Frame(x: 0, y: 1117, width: 1728, height: 0)),
        (inset: -20.0, expected: Frame(x: 0, y: 33, width: 1728, height: 1084)),
    ])
    func `a top inset moves the top down and never leaves a negative height`(inset: Double, expected: Frame) {
        #expect(Self.visible.insetTop(by: inset) == expected)
    }

    @Test(arguments: [
        // Over the top: moved down, x and width kept.
        (frame: Frame(x: 100, y: 0, width: 800, height: 500), expected: Frame(x: 100, y: 33, width: 800, height: 500)),
        // Then running past the bottom: shortened to fit.
        (
            frame: Frame(x: 100, y: 10, width: 800, height: 1200),
            expected: Frame(x: 100, y: 33, width: 800, height: 1084)
        ),
        // At or below the top: unchanged, even running past the bottom.
        (frame: Frame(x: 100, y: 33, width: 800, height: 500), expected: Frame(x: 100, y: 33, width: 800, height: 500)),
        (
            frame: Frame(x: 100, y: 200, width: 800, height: 1200),
            expected: Frame(x: 100, y: 200, width: 800, height: 1200)
        ),
    ])
    func `a frame above an area's top moves down to it and shrinks to fit only then`(frame: Frame, expected: Frame) {
        #expect(frame.movedBelowTop(of: Self.visible) == expected)
    }

    /// An inset taller than the display leaves a zero-height area; koko
    /// never asks for a zero-height window.
    @Test func `a frame above a zero-height area is not moved`() {
        let area = Self.visible.insetTop(by: 5_000)
        let frame = Frame(x: 100, y: 0, width: 800, height: 500)
        #expect(frame.movedBelowTop(of: area) == frame)
    }
}
