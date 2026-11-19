import KokoCore
import Testing

struct ZoneDividerTests {
    struct Move: Sendable, CustomTestStringConvertible {
        let template: String
        let zone: Int
        let edge: ZoneGeometry.Edge
        let position: Double
        let expected: [ZoneRect]

        var testDescription: String { "\(template): \(edge) edge of zone \(zone) to \(position)" }
    }

    private static func zones(of template: String) throws -> [ZoneRect] {
        try #require(BuiltInTemplates.all.first { $0.name == template }).zones
    }

    private static func isClose(_ a: [ZoneRect], _ b: [ZoneRect]) -> Bool {
        a.count == b.count
            && zip(a, b).allSatisfy {
                abs($0.x - $1.x) < 1e-9 && abs($0.y - $1.y) < 1e-9 && abs($0.w - $1.w) < 1e-9 && abs($0.h - $1.h) < 1e-9
            }
    }

    @Test(arguments: [
        Move(
            template: "Halves", zone: 0, edge: .right, position: 0.62,
            expected: [ZoneRect(0, 0, 0.62, 1), ZoneRect(0.62, 0, 0.38, 1)]),
        Move(
            template: "Halves", zone: 1, edge: .left, position: 0.62,
            expected: [ZoneRect(0, 0, 0.62, 1), ZoneRect(0.62, 0, 0.38, 1)]),
        Move(
            template: "Thirds", zone: 0, edge: .right, position: 0.4,
            expected: [ZoneRect(0, 0, 0.4, 1), ZoneRect(0.4, 0, 2.0 / 3 - 0.4, 1), ZoneRect(2.0 / 3, 0, 1.0 / 3, 1)]),
        Move(
            template: "Quarters", zone: 0, edge: .right, position: 0.6,
            expected: [
                ZoneRect(0, 0, 0.6, 0.5), ZoneRect(0.6, 0, 0.4, 0.5),
                ZoneRect(0, 0.5, 0.5, 0.5), ZoneRect(0.5, 0.5, 0.5, 0.5),
            ]),
        Move(
            template: "Priority", zone: 0, edge: .right, position: 0.7,
            expected: [ZoneRect(0, 0, 0.7, 1), ZoneRect(0.7, 0, 0.3, 0.5), ZoneRect(0.7, 0.5, 0.3, 0.5)]),
        Move(
            template: "Priority", zone: 1, edge: .bottom, position: 0.4,
            expected: [ZoneRect(0, 0, 0.6, 1), ZoneRect(0.6, 0, 0.4, 0.4), ZoneRect(0.6, 0.4, 0.4, 0.6)]),
        // The magnet.
        Move(
            template: "Halves", zone: 0, edge: .right, position: 0.49,
            expected: [ZoneRect(0, 0, 0.5, 1), ZoneRect(0.5, 0, 0.5, 1)]),
        Move(
            template: "Halves", zone: 0, edge: .right, position: 0.34,
            expected: [ZoneRect(0, 0, 1.0 / 3, 1), ZoneRect(1.0 / 3, 0, 2.0 / 3, 1)]),
        Move(
            template: "Halves", zone: 0, edge: .right, position: 0.42,
            expected: [ZoneRect(0, 0, 0.42, 1), ZoneRect(0.42, 0, 0.58, 1)]),
        // The clamp, on either side of the line.
        Move(
            template: "Halves", zone: 0, edge: .right, position: 0.97,
            expected: [ZoneRect(0, 0, 0.9, 1), ZoneRect(0.9, 0, 0.1, 1)]),
        Move(
            template: "Halves", zone: 1, edge: .left, position: 0.02,
            expected: [ZoneRect(0, 0, 0.1, 1), ZoneRect(0.1, 0, 0.9, 1)]),
    ])
    func `moving a zone edge moves every zone on its divider and keeps the layout a tiling`(move: Move) throws {
        let zones = try Self.zones(of: move.template)
        let moved = try #require(
            ZoneGeometry.movingDivider(zones, at: move.zone, edge: move.edge, to: move.position))

        #expect(Self.isClose(moved, move.expected), "got \(moved)")
        let area = { (zones: [ZoneRect]) in zones.reduce(0.0) { $0 + $1.w * $1.h } }
        #expect(abs(area(moved) - area(zones)) < 1e-9)
        for zone in moved {
            #expect(zone.x >= -1e-9 && zone.y >= -1e-9 && zone.x + zone.w <= 1 + 1e-9 && zone.y + zone.h <= 1 + 1e-9)
        }
        #expect(!ZoneGeometry.overlaps(moved, at: Array(moved.indices)))
    }

    @Test(arguments: [
        (0, ZoneGeometry.Edge.left),
        (0, .top),
        (0, .bottom),
        (1, .right),
    ])
    func `an edge on the border of the visible frame has no divider to move`(zone: Int, edge: ZoneGeometry.Edge) throws
    {
        let zones = try Self.zones(of: "Halves")
        #expect(ZoneGeometry.movingDivider(zones, at: zone, edge: edge, to: 0.3) == nil)
    }

    @Test func `a divider whose zones are already under the minimum side stays where it is`() throws {
        let zones = [
            ZoneRect(0, 0, 0.5, 1), ZoneRect(0.5, 0, 0.02, 1), ZoneRect(0.52, 0, 0.03, 1), ZoneRect(0.55, 0, 0.45, 1),
        ]
        let moved = try #require(ZoneGeometry.movingDivider(zones, at: 1, edge: .right, to: 0.53))
        #expect(Self.isClose(moved, zones), "got \(moved)")
    }

    @Test func `the magnet pulls within a fiftieth of the visible frame`() {
        #expect(DragTuning.standard.magnetDistance == 0.02)
    }
}
