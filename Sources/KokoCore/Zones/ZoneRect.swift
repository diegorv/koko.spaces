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

    /// Whether the zone is inside the unit square with a positive size. A
    /// settings variant definition or template with one that is not is
    /// dropped or never applied, so it can put no window off a display. A
    /// hair of slack lets thirds written as decimals still fit.
    package var isInsideUnitSquare: Bool {
        let slack = 1e-9
        return w > 0 && h > 0 && x >= -slack && y >= -slack && x + w <= 1 + slack && y + h <= 1 + slack
    }

    /// The area this zone shares with `other`, in fractions of the display.
    package func overlap(with other: ZoneRect) -> Double {
        let width = min(x + w, other.x + other.w) - max(x, other.x)
        let height = min(y + h, other.y + other.h) - max(y, other.y)
        return max(width, 0) * max(height, 0)
    }
}
