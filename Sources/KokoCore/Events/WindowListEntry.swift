/// One window in the CoreGraphics window list. The list covers every app's
/// windows, including ones Accessibility does not report.
package struct WindowListEntry: Equatable, Sendable {
    package var windowID: UInt32
    package var pid: Int32
    package var layer: Int
    package var bounds: Frame

    package init(windowID: UInt32, pid: Int32, layer: Int, bounds: Frame) {
        self.windowID = windowID
        self.pid = pid
        self.layer = layer
        self.bounds = bounds
    }
}
