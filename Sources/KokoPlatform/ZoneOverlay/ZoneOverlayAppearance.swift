// Copied from Plonk (MIT, Copyright (c) 2026 ostapondo), App/Sources/plonk/ZoneOverlay.swift (`ZoneAppearance`)
// and App/Sources/plonk/Ink+Zones.swift (the zone palette); no config, one colour per zone, fade times added.
import AppKit

/// How the zone overlay looks and how fast it comes and goes. A plain value:
/// nothing here is a setting.
package struct ZoneOverlayAppearance: Equatable, Sendable {
    /// The zone colours as 0xRRGGBB, in zone order: terracotta, ochre, sea
    /// green, slate blue, moss, brick rose.
    package static let palette: [UInt32] = [0xA6533F, 0x8C6929, 0x397768, 0x476983, 0x637438, 0xA04E57]

    /// Seconds the overlay takes to appear.
    package var fadeInDuration: TimeInterval
    /// Seconds the overlay takes to go away.
    package var fadeOutDuration: TimeInterval

    /// Under Reduce Motion the overlay appears and goes away at once.
    package init(isReduceMotionOn: Bool) {
        fadeInDuration = isReduceMotionOn ? 0 : 0.12
        fadeOutDuration = isReduceMotionOn ? 0 : 0.09
    }

    /// The palette entry of the zone at `index` in layout order; after the
    /// sixth zone the colours start again.
    package static func colorIndex(forZone index: Int) -> Int {
        max(0, index) % palette.count
    }

    /// The colour of the zone at `index` in layout order.
    package static func color(forZone index: Int) -> NSColor {
        let value = palette[colorIndex(forZone: index)]
        return NSColor(
            srgbRed: CGFloat((value >> 16) & 0xFF) / 255, green: CGFloat((value >> 8) & 0xFF) / 255,
            blue: CGFloat(value & 0xFF) / 255, alpha: 1)
    }
}
