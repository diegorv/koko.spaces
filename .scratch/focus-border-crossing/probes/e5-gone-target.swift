// E5 (Issue 00): where does the ring go when its target id is gone or not on screen? The ring is
// ordered above T, then ordered again with T's id after T closes (the old id), after T minimizes,
// after T's app hides, and while T is on another Space. "front of its layer: yes" in the log is the
// case that needs a guard.
//
// Creates: helper app probe-T (it closes, reopens, minimizes and hides only its own window) and the
// ring panel in this process. It touches no other window. The Space switch is done by hand.
//
// Run: ./run.sh e5, with koko quit and a second Space already created in Mission Control.
import AppKit

probeStart("e5")
let frames = helperFrames()
let ring = Ring()
var t: Helper!
/// Set by the Space step: the next active-Space change orders the ring above T from the other Space.
var orderOnSpaceChange = false

runSteps(
    setup: {
        t = Helper("T", frame: frames.t)
        ring.showAbove(t.windowID)
        ring.log("ring above T")
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main
        ) { _ in
            say("active Space changed")
            guard orderOnSpaceChange else { return }
            orderOnSpaceChange = false
            DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(300)) {
                ring.reorderLogged("T on another Space, ring ordered with T's id")
            }
        }
    },
    [
        Step("T closes its window; the ring is ordered again with the old id.") {
            t.call("close")
            ring.log("T closed")
            ring.reorderLogged("T closed, ring ordered with the old id")
        },
        Step("T opens a new window and the ring goes above it; T minimizes it and the ring is ordered again.") {
            t.call("reopen")
            ring.showAbove(t.windowID)
            ring.log("ring above T's new window")
            t.call("mini")
            ring.reorderLogged("T minimized, ring ordered with T's id")
        },
        Step("T comes back and the ring goes above it; T's app hides and the ring is ordered again.") {
            t.call("unmini")
            ring.reorder()
            ring.log("T back, ring above T")
            t.call("hide")
            ring.reorderLogged("T's app hidden, ring ordered with T's id")
        },
        Step("T's app un-hides and the ring goes above T. Then switch to another Space (the probe orders the ring with T's id there), look, and come back.") {
            t.call("unhide")
            ring.reorder()
            ring.log("T shown again, ring above T")
            orderOnSpaceChange = true
        },
        Step("Logs the final order.") { ring.log("end") },
    ])
