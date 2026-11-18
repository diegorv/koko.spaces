/// What the "Listen to the mouse" probe has seen so far.
package struct MouseProbeCounts: Equatable, Sendable {
    package var downs: Int
    package var drags: Int
    /// ⇧ was down during at least one drag.
    package var isShiftSeen: Bool

    package init(downs: Int = 0, drags: Int = 0, isShiftSeen: Bool = false) {
        self.downs = downs
        self.drags = drags
        self.isShiftSeen = isShiftSeen
    }

    /// Counts one mouse event; `isShiftDown` is read only for a drag.
    package mutating func count(_ event: MouseEvent, isShiftDown: () -> Bool) {
        switch event {
        case .down:
            downs += 1
        case .dragged:
            drags += 1
            if isShiftDown() { isShiftSeen = true }
        case .up:
            break
        }
    }
}
