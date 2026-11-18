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
}
