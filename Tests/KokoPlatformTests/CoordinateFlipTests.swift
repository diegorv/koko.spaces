import CoreGraphics
import KokoPlatform
import Testing

struct CoordinateFlipTests {

    private let mainDisplayHeight: CGFloat = 1117

    @Test func `flipping twice gives back the same rect`() {
        let rect = CGRect(x: 120, y: 40, width: 800, height: 600)
        let flipped = CoordinateFlip.flip(rect, mainDisplayHeight: mainDisplayHeight)
        #expect(flipped == CGRect(x: 120, y: 477, width: 800, height: 600))
        #expect(CoordinateFlip.flip(flipped, mainDisplayHeight: mainDisplayHeight) == rect)
    }

    @Test func `flipping twice gives back the same point`() {
        let point = CGPoint(x: 300, y: 200)
        let flipped = CoordinateFlip.flip(point, mainDisplayHeight: mainDisplayHeight)
        #expect(CoordinateFlip.flip(flipped, mainDisplayHeight: mainDisplayHeight) == point)
    }

    /// AppKit's y grows upward, so a display stacked above the main one has
    /// y beyond the main display's height there, and a negative y in the core.
    @Test func `a point on a display above the main one has a negative y`() {
        let appKitPoint = CGPoint(x: 500, y: mainDisplayHeight + 300)
        #expect(
            CoordinateFlip.flip(appKitPoint, mainDisplayHeight: mainDisplayHeight)
                == CGPoint(x: 500, y: -300))
    }
}
