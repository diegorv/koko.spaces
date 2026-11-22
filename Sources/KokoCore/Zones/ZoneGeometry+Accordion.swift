import CoreGraphics

extension ZoneGeometry {
    /// The frame of the window at `index` of the `count` windows of an
    /// accordion zone: the zone less `index` paddings on the leading side
    /// (left or top) and `count - 1 - index` on the trailing side, so the
    /// edges of the others show whichever window is in front. One window, or
    /// no padding, fills the zone. The padding shrinks so the window keeps
    /// at least 120 points on that axis, the least `inset` leaves a zone.
    package static func accordionFrame(
        in zone: CGRect, index: Int, count: Int, direction: AccordionDirection, padding: CGFloat
    ) -> CGRect {
        guard count > 1, padding > 0 else { return zone }
        let minimumSide: CGFloat = 120
        let side = direction == .horizontal ? zone.width : zone.height
        let step = min(padding, max((side - minimumSide) / CGFloat(count - 1), 0))
        let offset = CGFloat(index) * step
        let length = side - CGFloat(count - 1) * step
        switch direction {
        case .horizontal:
            return CGRect(x: zone.minX + offset, y: zone.minY, width: length, height: zone.height)
        case .vertical:
            return CGRect(x: zone.minX, y: zone.minY + offset, width: zone.width, height: length)
        }
    }
}
