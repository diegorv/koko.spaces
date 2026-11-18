// Ported from Plonk (MIT, Copyright (c) 2026 ostapondo), App/Tests/plonkTests/ZoneRectTests.swift.
import Foundation
import KokoCore
import Testing

struct ZoneRectTests {

    @Test func `a zone decodes without a name`() throws {
        let zones = try JSONDecoder().decode(
            [ZoneRect].self,
            from: Data(
                """
                [{"x": 0, "y": 0, "w": 0.5, "h": 1}]
                """.utf8))
        #expect(zones == [ZoneRect(0, 0, 0.5, 1)])
    }
}
