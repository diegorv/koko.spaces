// E6 (Issue 00): do E1 and E2 hold on the second display, and does the ring keep its frame across
// the display edge at the normal level? Needs arrangement A (the AW2724HF above the MacBook, see
// docs/manual-checks.md). T sits on the AW2724HF with its bottom edge on the shared edge, so the
// ring's outer 3 pt reach the MacBook. Runs E1's helper part (child window, sheet) and E2's click
// part (a click on T, ⌘Tab), and logs the ring's frame after it is set.
//
// Creates: helper apps probe-T and probe-C (C over T's right edge, in front) and the ring panel in
// this process. It touches no other window. The clicks and ⌘Tab are done by hand.
//
// Run: ./run.sh e6, with koko quit and the displays in arrangement A.
import AppKit

probeStart("e6")
guard let aw = NSScreen.screens.first(where: { $0.localizedName.contains("AW2724HF") }),
    let mac = NSScreen.screens.first(where: { $0 != aw })
else {
    say("the AW2724HF is not connected; E6 not run")
    exit(1)
}
// AppKit's y grows upwards: in arrangement A the AW2724HF's bottom is the MacBook's top.
guard aw.frame.minY == mac.frame.maxY else {
    say("the AW2724HF is not above the MacBook (arrangement A); E6 not run")
    exit(1)
}
let left = max(aw.frame.minX, mac.frame.minX) + 100
let tFrame = NSRect(x: left, y: aw.frame.minY, width: 560, height: 400)
let cFrame = NSRect(x: tFrame.maxX - 100, y: tFrame.minY + 80, width: 360, height: 260)
let ring = Ring()
var t: Helper!
var c: Helper!
var watching: String?

/// The ring's frame as set, and as the window server lists it.
func logRingFrame(_ step: String) {
    let listed = onScreen().first(where: { $0.id == ring.panel.windowNumber })?.bounds
    say("\(step): ring frame \(ring.panel.frame) (AppKit), listed bounds \(listed.map { "\($0)" } ?? "not on screen") (CG)")
}

runSteps(
    setup: {
        t = Helper("T", frame: tFrame)
        c = Helper("C", frame: cFrame)
        ring.showAbove(t.windowID)
        logRingFrame("ring above T on the AW2724HF")
        ring.log("ring above T, C in front, T's bottom edge on the MacBook's top edge")
        onActivation { app in
            guard app.processIdentifier == t.pid, let cause = watching else { return }
            watching = nil
            ring.reorderSchedule("after \(cause) (activation notice)")
        }
    },
    [
        Step("T adds a child window over its bottom edge; the ring is ordered above T again. Look at both displays.") {
            t.call("child")
            ring.log("after T's child")
            ring.reorderLogged("ring ordered above T with the child open")
        },
        Step("T opens a sheet; the ring is ordered above T again.") {
            t.call("sheet")
            ring.log("after T's sheet")
            ring.reorderLogged("ring ordered above T with the sheet open")
            logRingFrame("after the sheet")
        },
        Step("C goes in front of T and the watch is armed. Then click inside T where C does not cover it.") {
            c.call("front")
            ring.reorder()
            ring.log("C in front of T, ring above T")
            watching = "a click on T"
        },
        Step("C goes back in front of T and the watch is armed. Then ⌘Tab to probe-T.") {
            c.call("front")
            ring.reorder()
            ring.log("C in front of T, ring above T")
            watching = "⌘Tab to T"
        },
        Step("Logs the final order and frame.") {
            logRingFrame("end")
            ring.log("end")
        },
    ])
