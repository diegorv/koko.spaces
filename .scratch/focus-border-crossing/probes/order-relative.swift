// Invisible 8x8 click-through panel from this process only; never activates, never touches other windows.
import AppKit
let target = Int(CommandLine.arguments[1])!
func row(_ id: Int) -> String {
  let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as! [[String: Any]]
  let ids = list.map { $0[kCGWindowNumber as String] as! Int }
  guard let i = ids.firstIndex(of: id) else { return "not listed" }
  let layer = list[i][kCGWindowLayer as String] as! Int
  let next = i + 1 < ids.count ? "\(ids[i+1]) (\(list[i+1][kCGWindowOwnerName as String]!))" : "-"
  let prev = i > 0 ? "\(ids[i-1]) (\(list[i-1][kCGWindowOwnerName as String]!))" : "-"
  return "index \(i) layer \(layer); just in front: \(prev); just behind: \(next)"
}
let app = NSApplication.shared
app.setActivationPolicy(.prohibited)
let p = NSPanel(contentRect: NSRect(x: -1400, y: 300, width: 8, height: 8), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
p.isOpaque = false; p.backgroundColor = .clear; p.ignoresMouseEvents = true; p.hasShadow = false
p.collectionBehavior = [.canJoinAllSpaces, .transient]
p.level = .normal
p.order(.above, relativeTo: target)
RunLoop.main.run(until: Date().addingTimeInterval(0.2))
print("windowNumber", p.windowNumber)
print("normal, above target:", row(p.windowNumber))
p.order(.below, relativeTo: target)
RunLoop.main.run(until: Date().addingTimeInterval(0.2))
print("normal, below target:", row(p.windowNumber))
p.level = .floating
p.order(.above, relativeTo: target)
RunLoop.main.run(until: Date().addingTimeInterval(0.2))
print("floating, above target:", row(p.windowNumber))
p.orderOut(nil)
