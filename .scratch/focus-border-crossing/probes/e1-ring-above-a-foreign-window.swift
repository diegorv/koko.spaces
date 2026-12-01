// E1 (Issue 00): does the window server show the ring directly above a foreign target, under a
// covering window, and between the target and its child windows? Run it first: if E1 fails, the
// session ends.
//
// Creates: helper apps probe-T (a window, then a child window over its bottom edge and a sheet) and
// probe-C (a window over T's right edge, in front), and the ring panel in this process. It touches no
// other window: Chrome is only read from the on-screen list, and the ring is ordered relative to it;
// Chrome's window is never moved, raised or closed. Bubbles and the omnibox popup are opened by hand.
//
// Run: ./run.sh e1, with koko quit and the terminal at the right of the MacBook screen.
import AppKit

probeStart("e1")
let frames = helperFrames()
let ring = Ring()
var t: Helper!
var c: Helper!

/// Chrome closes its bubbles when it loses focus, so these steps do not order the ring on Enter: they watch
/// for a Chrome window that was not there when the step started (a bubble or the omnibox popup, at any
/// layer), for up to 20 s, and order the ring above Chrome's front window half a second after one appears.
func afterChromeAction(_ what: String) {
    let known = Set(onScreen().filter { $0.owner == "Google Chrome" }.map(\.id))
    var waited = 0
    func poll() {
        let fresh = onScreen().first { $0.owner == "Google Chrome" && !known.contains($0.id) }
        if let fresh {
            Labels.byID[fresh.id] = "Chrome new (layer \(fresh.layer))"
            say("\(what): a new Chrome window appeared, id \(fresh.id) layer \(fresh.layer)")
            DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(500)) {
                ring.log("\(what), before order")
                ring.reorderLogged("\(what), ring ordered above Chrome")
            }
        } else if waited < 20 {
            waited += 1
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { poll() }
        } else {
            say("\(what): no new Chrome window in 20 s; ring not ordered")
            ring.log("\(what), none appeared")
        }
    }
    poll()
}

runSteps(
    setup: {
        t = Helper("T", frame: frames.t)
        c = Helper("C", frame: frames.c)
        ring.showAbove(t.windowID)
        ring.log("ring above T, C over T's right edge")
    },
    [
        Step("T adds a child window over its bottom edge; the ring is ordered above T again. Look at both.") {
            t.call("child")
            ring.log("after T's child")
            ring.reorderLogged("ring ordered above T with the child open")
        },
        Step("T opens a sheet as wide as itself; the ring is ordered above T again. Look at both.") {
            t.call("sheet")
            ring.log("after T's sheet")
            ring.reorderLogged("ring ordered above T with the sheet open")
        },
        Step("The ring moves above Chrome's front window (put one on screen first, not under the terminal).") {
            guard let id = chromeWindowID() else {
                say("no Chrome window on screen; skip the Chrome steps")
                return
            }
            ring.showAbove(id)
            ring.log("ring above Chrome")
        },
        Step("Within 20 s: click Chrome and open a permission or download bubble over its edge. When it appears the ring is ordered above Chrome; look, then come back.") {
            afterChromeAction("bubble open")
        },
        Step("Within 20 s: click Chrome's address bar and type so the omnibox popup opens. When it appears the ring is ordered above Chrome; look, then come back.") {
            afterChromeAction("omnibox popup open")
        },
        Step("Logs the final order.") { ring.log("end") },
    ])
