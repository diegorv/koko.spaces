// Ported from Plonk (MIT, Copyright (c) 2026 ostapondo), App/Tests/plonkTests/ZoneGeometryTests.swift (BuiltinZoneSetsTests).
import KokoCore
import Testing

struct BuiltInTemplatesTests {

    @Test func `the built-in templates come in their panel order`() {
        #expect(
            BuiltInTemplates.all.map(\.name) == [
                "Full", "Halves", "Thirds", "60 / 40", "40 / 60", "Quarters", "Priority",
            ])
    }

    @Test(arguments: BuiltInTemplates.all)
    func `every template stays in bounds and does not overlap`(template: Template) {
        #expect(!template.zones.isEmpty)
        for zone in template.zones {
            #expect(zone.x >= 0 && zone.y >= 0)
            #expect(zone.x + zone.w <= 1.0001 && zone.y + zone.h <= 1.0001)
        }
        #expect(!ZoneGeometry.overlaps(template.zones, at: Array(template.zones.indices)))
    }

    @Test func `the default template exists`() {
        #expect(BuiltInTemplates.defaultName == "Halves")
        #expect(BuiltInTemplates.all.contains { $0.name == BuiltInTemplates.defaultName })
    }

    @Test(arguments: BuiltInTemplates.all)
    func `every template tiles the whole display`(template: Template) {
        let area = template.zones.reduce(0.0) { $0 + $1.w * $1.h }
        #expect(abs(area - 1.0) < 0.001)
        #expect(!ZoneGeometry.overlaps(template.zones, at: Array(template.zones.indices)))
    }
}
