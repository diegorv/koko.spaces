// Ported from Plonk (MIT, Copyright (c) 2026 ostapondo), App/Tests/plonkTests/ZoneGeometryTests.swift (ZoneSetEditingTests).
import KokoCore
import Testing

/// What happens to a zone layout once it is drawn: spanning zones, and telling
/// which zone a point or a window belongs to.
struct ZoneLayoutTests {

    private let thirds: [ZoneRect]
    private let quarters: [ZoneRect]
    private let halves: [ZoneRect]
    private let priority: [ZoneRect]

    init() throws {
        thirds = try Self.template("Thirds")
        quarters = try Self.template("Quarters")
        halves = try Self.template("Halves")
        priority = try Self.template("Priority")
    }

    private static func template(_ name: String) throws -> [ZoneRect] {
        try #require(BuiltInTemplates.all.first { $0.name == name }).zones
    }

    private func expectZone(
        _ zone: ZoneRect, _ x: Double, _ y: Double, _ w: Double, _ h: Double,
        sourceLocation: SourceLocation = #_sourceLocation
    ) {
        #expect(abs(zone.x - x) < 0.001, "x", sourceLocation: sourceLocation)
        #expect(abs(zone.y - y) < 0.001, "y", sourceLocation: sourceLocation)
        #expect(abs(zone.w - w) < 0.001, "w", sourceLocation: sourceLocation)
        #expect(abs(zone.h - h) < 0.001, "h", sourceLocation: sourceLocation)
    }

    // MARK: - spanning

    @Test func `spanning two columns gives their combined width`() {
        let span = ZoneGeometry.union(thirds[0], thirds[1])
        expectZone(ZoneRect(span.x, span.y, span.w, span.h), 0, 0, 2.0 / 3, 1)
    }

    @Test func `spanning is order independent`() {
        let forward = ZoneGeometry.union(quarters[0], quarters[3])
        let backward = ZoneGeometry.union(quarters[3], quarters[0])
        #expect(forward.x == backward.x && forward.y == backward.y)
        #expect(forward.w == backward.w && forward.h == backward.h)
    }

    /// Two diagonal quarters bound the whole display, so the pair between them
    /// comes along: the rect is what gets dropped into either way.
    @Test func `spanning diagonally takes the corners with it`() {
        let span = ZoneGeometry.union(quarters[0], quarters[3])
        expectZone(ZoneRect(span.x, span.y, span.w, span.h), 0, 0, 1, 1)
        #expect(ZoneGeometry.covered(quarters, by: span) == [0, 1, 2, 3])
    }

    @Test func `covered reports only the zones inside the span`() {
        let span = ZoneGeometry.union(thirds[0], thirds[1])
        #expect(ZoneGeometry.covered(thirds, by: span) == [0, 1])
    }

    // MARK: - hovering a shared edge

    @Test func `near the line between two columns picks the other one`() {
        // Just inside the first third, a hair from the boundary at x = 1/3.
        let neighbour = ZoneGeometry.neighbour(
            thirds, of: 0, atX: 0.33, y: 0.5,
            toleranceX: 0.01, toleranceY: 0.01)
        #expect(neighbour == 1)
    }

    @Test func `well inside a zone picks nothing`() {
        #expect(
            ZoneGeometry.neighbour(
                thirds, of: 0, atX: 0.1, y: 0.5,
                toleranceX: 0.01, toleranceY: 0.01) == nil)
    }

    @Test func `zero tolerance switches it off`() {
        #expect(
            ZoneGeometry.neighbour(
                thirds, of: 0, atX: 0.333, y: 0.5,
                toleranceX: 0, toleranceY: 0) == nil)
    }

    /// Between three columns the middle one is hovered and both its neighbours
    /// are in range; the nearer edge has to win rather than the lower index.
    @Test func `the nearer neighbour wins`() {
        let near = ZoneGeometry.neighbour(
            thirds, of: 1, atX: 0.66, y: 0.5,
            toleranceX: 0.05, toleranceY: 0.05)
        #expect(near == 2)
    }

    @Test func `an index outside the layout is refused`() {
        #expect(
            ZoneGeometry.neighbour(
                thirds, of: 9, atX: 0.5, y: 0.5,
                toleranceX: 0.1, toleranceY: 0.1) == nil)
    }

    // MARK: - reading a zone back off a frame

    @Test func `a frame recorded from a zone finds it again`() {
        #expect(ZoneGeometry.nearest(to: FractionRect(0.6, 0.5, 0.4, 0.5), in: priority) == 2)
    }

    /// Windows are dragged and resized by hand after they are placed, so a
    /// recorded frame is rarely the zone to the pixel.
    @Test func `a frame nudged off its zone still finds it`() {
        #expect(ZoneGeometry.nearest(to: FractionRect(0.02, 0.01, 0.49, 0.98), in: halves) == 0)
    }

    /// A window over the whole display has its centre inside every zone of the
    /// layout, which is exactly when picking one would be arbitrary.
    @Test func `a full display frame belongs to no zone`() {
        #expect(ZoneGeometry.nearest(to: FractionRect(0, 0, 1, 1), in: thirds) == nil)
    }

    @Test func `an empty layout has nothing to match`() {
        #expect(ZoneGeometry.nearest(to: FractionRect(0, 0, 0.5, 1), in: []) == nil)
    }

    @Test func `spanning a zone with itself changes nothing`() {
        let span = ZoneGeometry.union(thirds[1], thirds[1])
        expectZone(
            ZoneRect(span.x, span.y, span.w, span.h),
            thirds[1].x, thirds[1].y, thirds[1].w, thirds[1].h)
    }

    // MARK: - the zone a layout change moves a window to

    private func layout(_ rects: [ZoneRect]) -> ZoneLayout {
        var ids = IDCounters()
        return ZoneLayout(rects: rects, accordions: [], ids: &ids)
    }

    /// The three thirds' overlaps with the whole display are 1/3 computed
    /// from different edges, so they differ in the last bits.
    @Test func `the whole display over Thirds goes to the first third`() {
        #expect(layout(thirds).zone(overlappingMost: ZoneRect(0, 0, 1, 1))?.rect == thirds[0])
    }

    @Test func `the whole display over Halves goes to the left half`() {
        #expect(layout(halves).zone(overlappingMost: ZoneRect(0, 0, 1, 1))?.rect == halves[0])
    }

    @Test func `the 60 zone over Halves goes to the left half`() {
        #expect(layout(halves).zone(overlappingMost: ZoneRect(0, 0, 0.6, 1))?.rect == halves[0])
    }

    @Test func `the 40 zone over Halves goes to the right half`() {
        #expect(layout(halves).zone(overlappingMost: ZoneRect(0.6, 0, 0.4, 1))?.rect == halves[1])
    }
}
