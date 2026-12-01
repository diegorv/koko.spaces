// E2 (Issue 00): after the target is raised, where is the ring, and does an immediate re-order stick?
// Logs the ring's window number before its first show and after it. Raises: a click on T, ⌘Tab to
// probe-T, and a programmatic raise (T raises and activates its own window, standing in for koko's
// focus effect). After each, the ring is ordered above T at 0, 50, 100 and 200 ms, with the order
// before and after each; then it is ordered at 10 Hz for 10 s while the owner watches for flicker.
//
// Creates: helper apps probe-T and probe-C (C over T's right edge, in front) and the ring panel in
// this process. It touches no other window. The clicks and ⌘Tab are done by hand.
//
// Run: ./run.sh e2, with koko quit and the terminal at the right of the MacBook screen.
import AppKit

probeStart("e2")
let frames = helperFrames()
let ring = Ring()
var t: Helper!
var c: Helper!
/// Set by a step; the next activation of probe-T starts the re-order schedule.
var watching: String?

/// Puts C back in front of T and the ring above T, as before each raise.
func coverT() {
    c.call("front")
    ring.reorder()
    ring.log("C in front of T, ring above T")
}

runSteps(
    setup: {
        t = Helper("T", frame: frames.t)
        c = Helper("C", frame: frames.c)
        ring.showAbove(t.windowID)
        ring.log("ring above T, C in front")
        onActivation { app in
            guard app.processIdentifier == t.pid, let cause = watching else { return }
            watching = nil
            ring.reorderSchedule("after \(cause) (activation notice)")
        }
    },
    [
        Step("Arms the watch. Then click inside T where C does not cover it.") {
            watching = "a click on T"
        },
        Step("C goes back in front of T and the watch is armed. Then ⌘Tab to probe-T.") {
            coverT()
            watching = "⌘Tab to T"
        },
        Step("C goes back in front of T, then T raises and activates its own window; the schedule starts at T's report.") {
            coverT()
            t.call("raise")
            ring.reorderSchedule("after the programmatic raise (T's report)")
        },
        Step("The ring is ordered above T at 10 Hz for 10 s. Watch it for flicker; click into T and type.") {
            var orders = 0
            var misplaced = 0
            Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { timer in
                if !ring.isDirectlyAboveTarget { misplaced += 1 }
                ring.reorder()
                orders += 1
                if orders == 100 {
                    timer.invalidate()
                    say("10 Hz done: \(orders) orders; the ring was not directly above T before \(misplaced) of them")
                    ring.log("after 10 Hz")
                }
            }
        },
        Step("Logs the final order.") { ring.log("end") },
    ])
