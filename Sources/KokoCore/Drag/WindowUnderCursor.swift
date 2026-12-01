import CoreGraphics

/// The window a mouse-down at `point` grabs: the topmost layer-0 window
/// whose bounds contain the point, in the front-to-back order of the
/// CoreGraphics window list. Panels and menus at other layers are passed
/// over, so a background window is found wherever it shows (story 44).
/// Nil over the bare desktop. Windows in `skipped` (the focus border's
/// own panel, at layer 0 directly above the window it outlines) are passed over.
///
/// macOS also resizes a window from just outside its edge, where the
/// cursor is over its neighbour or the desktop. Such a grab starts on this
/// window (or none) and moves to the window that is resized, one of
/// `windowsNearCursor`, once the drag changes its size (`PointerService`).
package func windowUnderCursor(
    _ point: CGPoint, in windowList: [WindowListEntry], skipping skipped: Set<UInt32> = []
) -> WindowListEntry? {
    windowList.first { $0.layer == 0 && !skipped.contains($0.windowID) && $0.bounds.rect.contains(point) }
}

/// The windows a mouse-down at `point` may be resizing: every layer-0
/// window whose bounds, grown by `margin` on every side, contain the point,
/// front to back as in the CoreGraphics window list, less those in `skipped`.
package func windowsNearCursor(
    _ point: CGPoint, in windowList: [WindowListEntry], skipping skipped: Set<UInt32> = [],
    margin: Double = DragTuning.standard.resizeMargin
) -> [WindowListEntry] {
    windowList.filter {
        $0.layer == 0 && !skipped.contains($0.windowID)
            && $0.bounds.rect.insetBy(dx: -margin, dy: -margin).contains(point)
    }
}
