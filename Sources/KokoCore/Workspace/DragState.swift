import CoreGraphics

/// Where the drag tracker is in a drag. Transient: never part of the runtime state.
package enum DragState: Equatable, Sendable {
    case idle
    /// The button went down over a shown member of a workspace some display shows,
    /// which has not yet moved or changed size enough to tell which.
    case armed(Grab)
    /// The window moves at its own size. `highlighted` is the zone a drop
    /// would snap it to, nil when there is none.
    case moving(Grab, highlighted: ZoneID?)
    /// The window is resized by its edges; zones never show.
    case resizing(Grab)

    package var grab: Grab? {
        switch self {
        case .idle: nil
        case .armed(let grab), .moving(let grab, _), .resizing(let grab): grab
        }
    }
}

/// The window a drag holds and how far it has come.
package struct Grab: Equatable, Sendable {
    package let window: WindowKey
    /// The window's bounds at mouse-down.
    package let startFrame: Frame
    /// The window's bounds as of the latest pointer event.
    package var frame: Frame
    package var cursor: CGPoint
    package var isShiftDown: Bool

    package init(window: WindowKey, startFrame: Frame, frame: Frame, cursor: CGPoint, isShiftDown: Bool) {
        self.window = window
        self.startFrame = startFrame
        self.frame = frame
        self.cursor = cursor
        self.isShiftDown = isShiftDown
    }
}
