import KokoPlatform
import Testing

struct ZoneOverlayAppearanceTests {
    @Test func `the overlay fades in over 0.12 s and out over 0.09 s`() {
        let appearance = ZoneOverlayAppearance(isReduceMotionOn: false)

        #expect(appearance.fadeInDuration == 0.12)
        #expect(appearance.fadeOutDuration == 0.09)
    }

    @Test func `under Reduce Motion the overlay shows and hides at once`() {
        let appearance = ZoneOverlayAppearance(isReduceMotionOn: true)

        #expect(appearance.fadeInDuration == 0)
        #expect(appearance.fadeOutDuration == 0)
    }

    @Test(arguments: [(0, 0), (5, 5), (6, 0), (13, 1)])
    func `each zone takes the next of six colours, starting again after the sixth`(zone: Int, colour: Int) {
        #expect(ZoneOverlayAppearance.colorIndex(forZone: zone) == colour)
        #expect(ZoneOverlayAppearance.palette.count == 6)
    }
}
