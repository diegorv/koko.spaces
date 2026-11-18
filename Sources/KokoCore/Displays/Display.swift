/// One connected display as last observed, in the core's top-left space (SW-41).
package struct Display: Codable, Equatable, Sendable {
    package let id: DisplayID
    package var frame: Frame
    /// The frame less the menu bar and the Dock.
    package var visibleFrame: Frame
    /// The display that carries the menu bar.
    package var isMain: Bool

    package init(id: DisplayID, frame: Frame, visibleFrame: Frame, isMain: Bool) {
        self.id = id
        self.frame = frame
        self.visibleFrame = visibleFrame
        self.isMain = isMain
    }
}
