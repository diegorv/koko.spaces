// E8 (Issue 00): does the ring's own app activating itself bring the ring to the front of the normal
// level? This is koko opening its Settings or setup window, or the "activate koko" effect. The probe
// (the ring's process, an agent app like koko) puts an item "E8" in the menu bar; its menu item "Open S"
// brings the window S to the front the way koko's SettingsWindowController does: NSApp.activate(),
// makeKeyAndOrderFront, orderFrontRegardless. It starts from a menu click, as koko's does: cooperative
// activation is refused while the user is typing in another app, so an Enter in the terminal would not
// test koko's own path.
//
// Creates: helper apps probe-T and probe-C (C over T's right edge, in front), the ring panel, the "E8"
// status item and a normal window S (hidden until the menu item is chosen) in this process. S sits away
// from T. It touches no other window. The click back into C is done by hand.
//
// Run: ./run.sh e8, with koko quit and the terminal at the right of the MacBook screen.
import AppKit

probeStart("e8")
let frames = helperFrames()
let ring = Ring()
var t: Helper!
var c: Helper!
var s: NSWindow!
var statusItem: NSStatusItem!

/// The menu item's action: activates the probe's app and brings S to the front, then logs the result.
final class OpenS: NSObject {
    @objc func open() {
        ring.log("before the probe activates")
        say("probe active before the calls: \(NSApp.isActive)")
        NSApp.activate()
        s.makeKeyAndOrderFront(nil)
        s.orderFrontRegardless()
        say("probe active right after the calls: \(NSApp.isActive)")
        ring.log("right after the calls")
        DispatchQueue.main.asyncAfter(deadline: .now() + .seconds(1)) {
            say("probe active 1 s after the calls: \(NSApp.isActive)")
            ring.log("1 s after the calls")
        }
    }
}

let openS = OpenS()

runSteps(
    setup: {
        t = Helper("T", frame: frames.t)
        c = Helper("C", frame: frames.c)
        let area = NSScreen.screens.first?.visibleFrame ?? .zero
        s = openOwnWindow(NSRect(x: area.minX + 40, y: area.maxY - 220, width: 320, height: 180))
        s.orderOut(nil)
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.title = "E8"
        let menu = NSMenu()
        let item = NSMenuItem(title: "Open S", action: #selector(OpenS.open), keyEquivalent: "")
        item.target = openS
        menu.addItem(item)
        statusItem.menu = menu
        ring.showAbove(t.windowID)
        ring.log("ring above T, C in front, S hidden")
        onActivation { _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(200)) {
                ring.log("200 ms after the activation")
            }
        }
    },
    [
        Step("Before pressing Enter, click E8 in the menu bar and choose Open S, as you would open koko's Settings. Look at the ring. Enter logs the order.") {
            ring.log("after the menu click, S open")
        },
        Step("Logs the order. Then click into C.") { ring.log("before the click into C") },
        Step("Logs the final order.") { ring.log("end") },
    ])
