// Copied from Plonk (MIT, Copyright (c) 2026 ostapondo), App/Sources/plonk/CGSpace.swift.
import CoreGraphics

/// SW-41: AppKit's global space has its origin at the bottom-left of the main
/// display with y growing upward; the core, like CoreGraphics and Accessibility,
/// puts it at the top-left with y growing downward. Same x, y mirrored about the
/// main display's height, so the flip is its own inverse and one function
/// converts either way. The height is a parameter so the flip stays pure.
package enum CoordinateFlip {
    package static func flip(_ point: CGPoint, mainDisplayHeight: CGFloat) -> CGPoint {
        CGPoint(x: point.x, y: mainDisplayHeight - point.y)
    }

    package static func flip(_ rect: CGRect, mainDisplayHeight: CGFloat) -> CGRect {
        CGRect(x: rect.minX, y: mainDisplayHeight - rect.maxY, width: rect.width, height: rect.height)
    }
}
