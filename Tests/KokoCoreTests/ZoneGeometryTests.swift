// Ported from Plonk (MIT, Copyright (c) 2026 ostapondo), App/Tests/plonkTests/ZoneGeometryTests.swift and DeskMemoryTests.swift.
import CoreGraphics
import KokoCore
import Testing

struct ZoneGeometryTests {

    // MARK: - overlaps

    @Test func `touching zones do not overlap`() {
        let zones = [ZoneRect(0, 0, 0.5, 1), ZoneRect(0.5, 0, 0.5, 1)]
        #expect(!ZoneGeometry.overlaps(zones, at: [0, 1]))
    }

    @Test func `intersecting zones overlap`() {
        let zones = [ZoneRect(0, 0, 0.5, 1), ZoneRect(0.45, 0, 0.5, 1)]
        #expect(ZoneGeometry.overlaps(zones, at: [1]))
    }

    // MARK: - fractions

    /// The inverse of the frame a fraction lands at, so what is recorded is
    /// what puts the window back.
    @Test func `a fraction round trips through a frame`() throws {
        let visible = CGRect(x: 100, y: 25, width: 1000, height: 575)
        let fraction = FractionRect(0.2, 0.1, 0.5, 0.4)
        let frame = ZoneGeometry.frame(for: fraction, in: visible)
        let back = try #require(ZoneGeometry.fraction(of: frame, in: visible))
        #expect(abs(back.x - 0.2) < 0.0001 && abs(back.w - 0.5) < 0.0001)
        #expect(ZoneGeometry.fraction(of: frame, in: .zero) == nil)
    }

    // MARK: - accordion

    private static let accordionZone = CGRect(x: 0, y: 0, width: 700, height: 900)

    @Test(arguments: [
        (0, 1, AccordionDirection.horizontal, CGRect(x: 0, y: 0, width: 700, height: 900)),
        (0, 1, AccordionDirection.vertical, CGRect(x: 0, y: 0, width: 700, height: 900)),
        (0, 2, AccordionDirection.horizontal, CGRect(x: 0, y: 0, width: 670, height: 900)),
        (1, 2, AccordionDirection.horizontal, CGRect(x: 30, y: 0, width: 670, height: 900)),
        (0, 3, AccordionDirection.vertical, CGRect(x: 0, y: 0, width: 700, height: 840)),
        (1, 3, AccordionDirection.vertical, CGRect(x: 0, y: 30, width: 700, height: 840)),
        (2, 3, AccordionDirection.vertical, CGRect(x: 0, y: 60, width: 700, height: 840)),
    ])
    func `an accordion window is the zone less the edges of the windows before and after it`(
        index: Int, count: Int, direction: AccordionDirection, expected: CGRect
    ) {
        let frame = ZoneGeometry.accordionFrame(
            in: Self.accordionZone, index: index, count: count, direction: direction, padding: 30)
        #expect(frame == expected)
    }

    @Test(arguments: 0..<3)
    func `with no padding every accordion window fills the zone`(index: Int) {
        for direction in [AccordionDirection.horizontal, .vertical] {
            let frame = ZoneGeometry.accordionFrame(
                in: Self.accordionZone, index: index, count: 3, direction: direction, padding: 0)
            #expect(frame == Self.accordionZone)
        }
    }

    @Test func `the padding shrinks so the front window keeps 120 points`() {
        // 60 asked for, 40 given: three windows in 200 points.
        let zone = CGRect(x: 10, y: 0, width: 200, height: 900)
        let frames = (0..<3).map {
            ZoneGeometry.accordionFrame(in: zone, index: $0, count: 3, direction: .horizontal, padding: 60)
        }
        #expect(frames.map(\.width) == [120, 120, 120])
        #expect(frames.map(\.minX) == [10, 50, 90])
        let narrow = CGRect(x: 0, y: 0, width: 100, height: 900)
        #expect(
            ZoneGeometry.accordionFrame(in: narrow, index: 1, count: 2, direction: .horizontal, padding: 30) == narrow)
    }
}
