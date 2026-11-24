// Ported to e2e/native/kh (real-e2e Issue 04); deleted with the smoke in real-e2e Issue 20.
import CoreGraphics
import Foundation
// Usage: drag x1 y1 x2 y2 [shift]. A left-button drag in CG coordinates, in small steps.
let a = CommandLine.arguments.dropFirst().prefix(4).map { Double($0)! }
let shift = CommandLine.arguments.contains("shift")
let src = CGEventSource(stateID: .hidSystemState)
func post(_ type: CGEventType, _ x: Double, _ y: Double) {
    let e = CGEvent(mouseEventSource: src, mouseType: type, mouseCursorPosition: CGPoint(x: x, y: y), mouseButton: .left)!
    if shift { e.flags = .maskShift }
    e.post(tap: .cghidEventTap)
}
post(.mouseMoved, a[0], a[1]); usleep(150_000)
post(.leftMouseDown, a[0], a[1]); usleep(200_000)
let steps = 40
for i in 1...steps {
    let t = Double(i) / Double(steps)
    post(.leftMouseDragged, a[0] + (a[2] - a[0]) * t, a[1] + (a[3] - a[1]) * t); usleep(15_000)
}
usleep(300_000)
post(.leftMouseUp, a[2], a[3])
