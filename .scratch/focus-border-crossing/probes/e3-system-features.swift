// E3 (Issue 00): does a layer-0 click-through ring above a window get in the way of the system?
// The ring sits above T with each of four flag sets in turn: {transient, ignoresCycle} and
// {stationary, ignoresCycle}, each with and without joinAllSpaces. For each, the owner runs the
// checklist below by hand.
//
// Creates: helper app probe-T, a normal window S in this process (so ⌘` can be tried in the ring's
// own app too, as koko's Settings would be), and the ring panel in this process. It touches no other
// window.
//
// Run: ./run.sh e3, with koko quit and the terminal at the right of the MacBook screen.
import AppKit

probeStart("e3")
let frames = helperFrames()
let ring = Ring()
var t: Helper!

let checklist = """
    Checklist for each flag set:
      1. click, scroll and drag-select inside T; resize T from just outside its edge, where the ring lies;
      2. ⌘⇧4 then space over T: which window does the picker highlight? (Esc to cancel);
      3. ⌘` with T active, and ⌘` after clicking S: does the ring take part?
      4. right-click probe-T in the Dock: which windows does its list show?
    """

let flagSets: [NSWindow.CollectionBehavior] = [
    [.transient, .ignoresCycle, .canJoinAllSpaces],
    [.transient, .ignoresCycle],
    [.stationary, .ignoresCycle, .canJoinAllSpaces],
    [.stationary, .ignoresCycle],
]

runSteps(
    setup: {
        t = Helper("T", frame: frames.t)
        let area = NSScreen.screens.first?.visibleFrame ?? .zero
        _ = openOwnWindow(NSRect(x: area.minX + 40, y: area.maxY - 220, width: 320, height: 180))
        print(checklist)
        say("checklist printed")
    },
    flagSets.map { flags in
        Step("The ring goes above T with flags \(Ring.describe(flags)). Then run the checklist.") {
            ring.setFlags(flags)
            ring.showAbove(t.windowID)
            ring.log("ring above T with \(Ring.describe(flags))")
        }
    } + [Step("Logs the final order.") { ring.log("end") }])
