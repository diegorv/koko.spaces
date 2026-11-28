/// One connected display as last observed, in the core's top-left space (SW-41).
package struct Display: Codable, Equatable, Sendable {
    package let id: DisplayID
    package var frame: Frame
    /// The frame less the menu bar and the Dock, and less the bar's top
    /// inset (`barTopInset`).
    package var visibleFrame: Frame
    /// The display that carries the menu bar.
    package var isMain: Bool
    /// The points `barTopInset` took off the top of macOS's visible frame
    /// to make `visibleFrame`; 0 with no inset. Not saved: every
    /// observation brings it, and a relaunch may bring another value.
    package var barTopInset: Double = 0
    /// The name macOS gives the display (`NSScreen.localizedName`), for the
    /// HUD and the CLI's messages; nil when it was not read. Not saved:
    /// every observation brings it.
    package var name: String?
    /// The display is the Mac's own panel (`CGDisplayIsBuiltin`), whose
    /// slot is always `built-in`. Not saved, as `name` is not.
    package var isBuiltIn: Bool = false

    private enum CodingKeys: String, CodingKey {
        case id, frame, visibleFrame, isMain
    }

    package init(
        id: DisplayID, frame: Frame, visibleFrame: Frame, isMain: Bool, barTopInset: Double = 0, name: String? = nil,
        isBuiltIn: Bool = false
    ) {
        self.id = id
        self.frame = frame
        self.visibleFrame = visibleFrame
        self.isMain = isMain
        self.barTopInset = barTopInset
        self.name = name
        self.isBuiltIn = isBuiltIn
    }

    /// `frame` kept off the bar's band on this display (MVP 03 Issue 24):
    /// with an inset, a frame whose top is above `visibleFrame` is moved
    /// down to it and shortened to fit (`Frame.movedBelowTop(of:)`); with
    /// none, `frame` as it is, so a `barTopInset` of 0 changes nothing.
    package func keptBelowBar(_ frame: Frame) -> Frame {
        barTopInset > 0 ? frame.movedBelowTop(of: visibleFrame) : frame
    }
}
