// Copied from Plonk (MIT, Copyright (c) 2026 ostapondo), App/Sources/plonk/FracRect.swift.

/// A window frame as fractions of a display's visible frame: origin top-left,
/// each side in 0...1.
package struct FractionRect: Equatable, Sendable {
    package let x, y, w, h: Double

    package init(_ x: Double, _ y: Double, _ w: Double, _ h: Double) {
        self.x = x
        self.y = y
        self.w = w
        self.h = h
    }
}
