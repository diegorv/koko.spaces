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
}
