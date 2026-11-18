/// The link between a window key and the window as macOS sees it now. Valid
/// only within the boot session that recorded it.
package struct LiveBinding: Codable, Equatable, Sendable {
    package var pid: Int32
    /// The app process's start time, in seconds; a re-match allows 0.5 s of drift.
    package var processStart: Double
    /// The CoreGraphics window id, read with `_AXUIElementGetWindow` (ADR-0004).
    package var windowID: UInt32

    package init(pid: Int32, processStart: Double, windowID: UInt32) {
        self.pid = pid
        self.processStart = processStart
        self.windowID = windowID
    }
}
