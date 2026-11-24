// Ported to e2e/native/kh (real-e2e Issue 04); deleted with the smoke in real-e2e Issue 20.
import AppKit
import CoreGraphics
import Foundation
// Prints displays and windows as JSON, all in CG coordinates (top-left of the main display).
// Each screen's visible frame (less the menu bar and the Dock) is under "visible".
// Without an NSApplication, macOS leaves a non-main display's menu bar in its
// visible frame (seen with the AW2724HF above the MacBook: 1080 instead of 1050).
_ = NSApplication.shared
let mainH = NSScreen.screens.first!.frame.height
var screens: [[String: Any]] = []
for (i, s) in NSScreen.screens.enumerated() {
    let f = s.frame
    let v = s.visibleFrame
    screens.append(["name": s.localizedName, "main": i == 0,
                    "x": f.minX, "y": mainH - f.maxY, "w": f.width, "h": f.height,
                    "visible": ["x": v.minX, "y": mainH - v.maxY, "w": v.width, "h": v.height]])
}
let list = CGWindowListCopyWindowInfo([.optionAll, .excludeDesktopElements], kCGNullWindowID) as! [[String: Any]]
var wins: [[String: Any]] = []
for w in list {
    guard let b = w[kCGWindowBounds as String] as? [String: CGFloat],
          let owner = w[kCGWindowOwnerName as String] as? String else { continue }
    wins.append(["owner": owner, "pid": w[kCGWindowOwnerPID as String] ?? 0,
                 "id": w[kCGWindowNumber as String] ?? 0, "layer": w[kCGWindowLayer as String] ?? 0,
                 "onscreen": (w[kCGWindowIsOnscreen as String] as? Bool) ?? false,
                 "alpha": w[kCGWindowAlpha as String] ?? 1,
                 "x": b["X"]!, "y": b["Y"]!, "w": b["Width"]!, "h": b["Height"]!])
}
let data = try! JSONSerialization.data(withJSONObject: ["screens": screens, "windows": wins])
FileHandle.standardOutput.write(data)
