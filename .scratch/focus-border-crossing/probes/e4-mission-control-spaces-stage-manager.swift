// E4 (Issue 00): what does the ring do in Mission Control, Stage Manager, on a Space change and next
// to a native-fullscreen Space? Mission Control, the Space switches and Stage Manager are done by
// hand; the probe logs the order at each step and 300 ms after every active-Space change, so
// nothing needs Enter while the terminal is on another Space.
//
// Creates: helper apps probe-T and probe-C (C goes into native fullscreen in one step) and the ring
// panel in this process. It touches no other window.
//
// Run: ./run.sh e4, with koko quit and a second Space already created in Mission Control.
import AppKit

probeStart("e4")
let frames = helperFrames()
let ring = Ring()
var t: Helper!
var c: Helper!

runSteps(
    setup: {
        t = Helper("T", frame: frames.t)
        c = Helper("C", frame: frames.c)
        ring.showAbove(t.windowID)
        ring.log("ring above T")
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main
        ) { _ in
            say("active Space changed")
            DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(300)) {
                ring.log("300 ms after the Space change")
            }
        }
    },
    [
        Step("Logs the order. Then open Mission Control, see whether the ring is a thumbnail or stays on screen, and close it.") {
            ring.log("before Mission Control")
        },
        Step("Logs the order after Mission Control. Then switch to a second Space (the ring joins all Spaces), look for the ring, and come back.") {
            ring.log("after Mission Control")
        },
        Step("Drops joinAllSpaces and orders the ring above T. Then switch to the second Space, look, and come back.") {
            ring.setFlags([.transient, .ignoresCycle])
            ring.showAbove(t.windowID)
            ring.log("ring above T without joinAllSpaces")
        },
        Step("Restores joinAllSpaces and puts C into native fullscreen. Go to C's fullscreen Space if macOS did not, look for the ring, and come back.") {
            ring.setFlags(Ring.defaultFlags)
            ring.showAbove(t.windowID)
            ring.log("ring above T, joinAllSpaces again")
            c.call("fullscreen")
        },
        Step("Takes C out of fullscreen. Then, only if you use Stage Manager, go to the next step.") {
            c.call("fullscreen")
            ring.log("C out of fullscreen")
        },
        Step("Logs the order every 3 s for 30 s. Meanwhile turn Stage Manager on, switch to a stage without T, back to T's stage, and turn it off if you turned it on.") {
            for n in 1...10 {
                DispatchQueue.main.asyncAfter(deadline: .now() + .seconds(3 * n)) {
                    ring.log("Stage Manager watch, \(3 * n) s")
                }
            }
        },
        Step("Logs the final order.") { ring.log("end") },
    ])
