// E7 (Issue 00): is option 3 a usable fallback? The ring is ordered below T, fully outside its edge,
// and as a second variant 6 pt outside plus 6 pt under T so it runs under T's rounded corners. Each
// is compared with koko's look (6 pt centred on the edge, above T) and with the same ring above T as a
// control, at full alpha and with T at 80% window alpha. Last, T is raised by hand from behind C, to see
// the missing segments of a ring below.
//
// Creates: helper apps probe-T (it changes only its own window's alpha) and probe-C (C over T's right
// edge, in front) and the ring panel in this process. It touches no other window.
//
// Run: ./run.sh e7, with koko quit and the terminal at the right of the MacBook screen.
import AppKit

probeStart("e7")
let frames = helperFrames()
let ring = Ring()
var t: Helper!
var c: Helper!

/// The looks compared: koko's above T, option 3's two variants below T, and the same two variants above T
/// as controls, so the colour next to the edge is compared at equal geometry.
func showCentredAbove(_ step: String) {
    ring.showAbove(t.windowID)
    ring.log("\(step): centred on the edge, above T")
}

func showOutset(above: Bool, under: Bool, _ step: String) {
    guard let frame = appKitFrame(of: t.windowID) else { return }
    ring.place(around: frame, outset: 6, stroke: under ? 12 : 6, radius: 18)
    if above { ring.orderAbove(t.windowID) } else { ring.orderBelow(t.windowID) }
    ring.log(
        "\(step): \(under ? "6 pt outside and 6 pt under T's corners" : "fully outside the edge"), \(above ? "above" : "below") T"
    )
}

runSteps(
    setup: {
        t = Helper("T", frame: frames.t)
        c = Helper("C", frame: frames.c)
        showCentredAbove("T at full alpha")
    },
    [
        Step("Ring fully outside T's edge, below T. Compare the colour next to the edge and the corners.") {
            showOutset(above: false, under: false, "T at full alpha")
        },
        Step("Ring 6 pt outside and 6 pt under T, below T, so it runs under T's corners.") {
            showOutset(above: false, under: true, "T at full alpha")
        },
        Step("Control: the fully-outside ring, same geometry, above T.") {
            showOutset(above: true, under: false, "T at full alpha")
        },
        Step("Control: the under-the-corners ring, same geometry, above T.") {
            showOutset(above: true, under: true, "T at full alpha")
        },
        Step("T at 80% alpha; ring centred above T.") {
            t.call("alpha 0.8")
            showCentredAbove("T at 80% alpha")
        },
        Step("T at 80% alpha; ring fully outside, below T.") { showOutset(above: false, under: false, "T at 80% alpha") },
        Step("T at 80% alpha; ring under T's corners, below T.") { showOutset(above: false, under: true, "T at 80% alpha") },
        Step("T at 80% alpha; control: fully outside, above T.") { showOutset(above: true, under: false, "T at 80% alpha") },
        Step("T at 80% alpha; control: under T's corners, above T.") { showOutset(above: true, under: true, "T at 80% alpha") },
        Step("T back to full alpha, C in front of T, ring fully outside below T. Then click T to raise it from behind C and note the missing ring segments.") {
            t.call("alpha 1")
            c.call("front")
            showOutset(above: false, under: false, "C in front of T")
        },
        Step("Logs the order after the raise.") { ring.log("after T was raised by hand") },
    ])
