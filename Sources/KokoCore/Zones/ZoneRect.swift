// Copied from Plonk (MIT, Copyright (c) 2026 ostapondo), App/Sources/plonk/ZoneRect.swift.

/// One zone's rectangle: fractions of a display's visible frame, origin top-left.
package struct ZoneRect: Codable, Equatable, Sendable {
    package var x: Double
    package var y: Double
    package var w: Double
    package var h: Double

    package init(_ x: Double, _ y: Double, _ w: Double, _ h: Double) {
        self.x = x
        self.y = y
        self.w = w
        self.h = h
    }

    package var fraction: FractionRect { FractionRect(x, y, w, h) }
}
