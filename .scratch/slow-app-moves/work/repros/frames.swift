// Prints a line each time the set of on-screen frames of the given pid's layer-0 windows changes.
import CoreGraphics
import Foundation
let pid = Int32(CommandLine.arguments[1])!
let df = DateFormatter(); df.dateFormat = "HH:mm:ss.SSS"
var last = ""
setvbuf(stdout, nil, _IOLBF, 0)
while true {
  let list = CGWindowListCopyWindowInfo([.optionAll, .excludeDesktopElements], kCGNullWindowID) as! [[String: Any]]
  var parts: [String] = []
  for w in list where (w[kCGWindowOwnerPID as String] as? Int32) == pid && (w[kCGWindowLayer as String] as? Int) == 0 {
    let b = w[kCGWindowBounds as String] as! [String: Double]
    let on = (w[kCGWindowIsOnscreen as String] as? Bool) ?? false
    let wid = w[kCGWindowNumber as String] as! Int
    if Int(b["Width"]!) < 100 { continue }
    parts.append("wid=\(wid) on=\(on) \(Int(b["X"]!)),\(Int(b["Y"]!)) \(Int(b["Width"]!))x\(Int(b["Height"]!))")
  }
  let s = parts.joined(separator: " | ")
  if s != last { print(df.string(from: Date()), s); last = s }
  usleep(50_000)
}
