// Reads the app's AXWindows every 100 ms with a 250 ms timeout; prints only when answering flips.
import ApplicationServices
import Foundation
let pid = Int32(CommandLine.arguments[1])!
let df = DateFormatter(); df.dateFormat = "HH:mm:ss.SSS"
setvbuf(stdout, nil, _IOLBF, 0)
let app = AXUIElementCreateApplication(pid)
AXUIElementSetMessagingTimeout(app, 0.25)
var lastOK: Bool? = nil
var since = Date()
while true {
  var v: CFTypeRef?
  let t0 = Date()
  let err = AXUIElementCopyAttributeValue(app, kAXWindowsAttribute as CFString, &v)
  let ms = Int(Date().timeIntervalSince(t0) * 1000)
  let ok = err == .success
  if ok != lastOK {
    let held = lastOK == nil ? "" : String(format: " (previous state lasted %.2f s)", Date().timeIntervalSince(since))
    print(df.string(from: Date()), ok ? "ANSWERING" : "NOT-ANSWERING err=\(err.rawValue)", "\(ms)ms" + held)
    lastOK = ok; since = Date()
  }
  usleep(100_000)
}
