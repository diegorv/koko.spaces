import CoreGraphics

/// The window a mouse-down at `point` grabs: the topmost layer-0 window
/// whose bounds contain the point, in the front-to-back order of the
/// CoreGraphics window list. Panels and menus at other layers are passed
/// over, so a background window is found wherever it shows (story 44).
/// Nil over the bare desktop.
package func windowUnderCursor(_ point: CGPoint, in windowList: [WindowListEntry]) -> WindowListEntry? {
    windowList.first { $0.layer == 0 && $0.bounds.rect.contains(point) }
}
