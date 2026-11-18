// Ported from Plonk (MIT, Copyright (c) 2026 ostapondo), App/Tests/plonkTests/GrabMoveTests.swift (ZoneGapTests).
import CoreGraphics
import KokoCore
import Testing

struct ZoneGapTests {

    @Test func `a gap shrinks the rect on every side`() {
        let inset = ZoneGeometry.inset(CGRect(x: 0, y: 0, width: 800, height: 600), by: 10)
        #expect(inset == CGRect(x: 10, y: 10, width: 780, height: 580))
    }

    @Test func `no gap changes nothing`() {
        let rect = CGRect(x: 0, y: 0, width: 800, height: 600)
        #expect(ZoneGeometry.inset(rect, by: 0) == rect)
    }

    /// A wide gap on a narrow zone would otherwise produce a null rect, and a
    /// window set to a null rect goes to an infinite origin.
    @Test func `a gap wider than the zone is clamped rather than inverting`() {
        let narrow = CGRect(x: 0, y: 0, width: 130, height: 130)
        let inset = ZoneGeometry.inset(narrow, by: 40)
        #expect(inset.width > 0 && inset.height > 0)
        #expect(!inset.isNull && !inset.isInfinite)
        #expect(inset.width <= narrow.width && inset.height <= narrow.height)
    }

    @Test func `a zone at the minimum is left alone`() {
        let tiny = CGRect(x: 0, y: 0, width: 100, height: 90)
        #expect(ZoneGeometry.inset(tiny, by: 40) == tiny)
    }

    /// The visible frame of a laptop display with the menu bar taken off, which
    /// is what every fraction is a fraction of.
    private let visible = CGRect(x: 0, y: 33, width: 1728, height: 1084)

    @Test func `a fraction becomes its share of the visible area`() {
        let left = ZoneGeometry.frame(for: FractionRect(0, 0, 0.5, 1), in: visible)
        #expect(left == CGRect(x: 0, y: 33, width: 864, height: 1084))
    }

    /// The offset is not the origin: a zone that does not start at the display
    /// edge has to keep the visible area's own origin under it.
    @Test func `a fraction is measured from the visible origin`() {
        let right = ZoneGeometry.frame(for: FractionRect(0.5, 0, 0.5, 1), in: visible)
        #expect(right == CGRect(x: 864, y: 33, width: 864, height: 1084))
    }

    /// Every way of reaching a zone computes its frame here, so the gap comes
    /// off the same way whoever asks.
    @Test func `the gap comes off the zone whoever asks for it`() {
        let leftThird = FractionRect(0, 0, 1.0 / 3.0, 1)
        #expect(
            ZoneGeometry.frame(for: leftThird, in: visible, gap: 8)
                == CGRect(x: 8, y: 41, width: 560, height: 1068))
    }

    /// Without a gap a fraction is taken literally: nothing is taken off it.
    @Test func `an explicit fraction keeps its full size`() {
        let frame = ZoneGeometry.frame(for: FractionRect(0, 0, 0.6, 1), in: visible)
        #expect(frame.width == visible.width * 0.6)
        #expect(frame.origin == CGPoint(x: 0, y: 33))
    }
}
