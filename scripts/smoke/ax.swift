import AppKit
import ApplicationServices
// Usage: ax <bundle-id>. Prints each window's title, its frame (CG coordinates, top-left
// of the main display) and the text fields and buttons inside it.
let bid = CommandLine.arguments[1]
func attr(_ e: AXUIElement, _ a: String) -> AnyObject? {
    var v: AnyObject?; return AXUIElementCopyAttributeValue(e, a as CFString, &v) == .success ? v : nil
}
// Usage: ax focused: the front app's name and bundle id and the CoreGraphics id of
// its focused window, null when it has none (koko, in front with no window shown).
@_silgen_name("_AXUIElementGetWindow") func _AXUIElementGetWindow(_ e: AXUIElement, _ id: UnsafeMutablePointer<CGWindowID>) -> AXError
if bid == "focused" {
    let front = NSWorkspace.shared.frontmostApplication
    var window: Any = NSNull()
    if let pid = front?.processIdentifier, let w = attr(AXUIElementCreateApplication(pid), kAXFocusedWindowAttribute) {
        var id: CGWindowID = 0
        if _AXUIElementGetWindow(w as! AXUIElement, &id) == .success, id != 0 { window = id }
    }
    FileHandle.standardOutput.write(try! JSONSerialization.data(withJSONObject: ["app": front?.localizedName ?? "", "bundle": front?.bundleIdentifier ?? "", "window": window]))
    exit(0)
}
guard let app = NSRunningApplication.runningApplications(withBundleIdentifier: bid).first else { print("{}"); exit(0) }
let root = AXUIElementCreateApplication(app.processIdentifier)
// Usage: ax <bundle-id> press <window title> <button title>: presses that button.
if CommandLine.arguments.count == 5, CommandLine.arguments[2] == "press" {
    func find(_ e: AXUIElement, _ t: String, _ d: Int = 0) -> AXUIElement? {
        if d > 25 { return nil }
        if (attr(e, kAXRoleAttribute) as? String) == kAXButtonRole,
           ((attr(e, kAXTitleAttribute) as? String) ?? (attr(e, kAXDescriptionAttribute) as? String)) == t { return e }
        for c in (attr(e, kAXChildrenAttribute) as? [AXUIElement]) ?? [] { if let f = find(c, t, d + 1) { return f } }
        return nil
    }
    for w in (attr(root, kAXWindowsAttribute) as? [AXUIElement]) ?? [] where (attr(w, kAXTitleAttribute) as? String) == CommandLine.arguments[3] {
        if let b = find(w, CommandLine.arguments[4]) { print(AXUIElementPerformAction(b, kAXPressAction as CFString) == .success ? "pressed" : "failed"); exit(0) }
    }
    print("not found"); exit(1)
}
var out: [[String: Any]] = []
func walk(_ e: AXUIElement, _ fields: inout [[String: Any]], _ buttons: inout [String], depth: Int = 0) {
    if depth > 25 { return }
    let role = attr(e, kAXRoleAttribute) as? String ?? ""
    if role == kAXTextFieldRole {
        fields.append(["value": attr(e, kAXValueAttribute) as? String ?? "",
                       "selected": attr(e, kAXSelectedTextAttribute) as? String ?? "",
                       "focused": attr(e, kAXFocusedAttribute) as? Bool ?? false])
    } else if role == kAXButtonRole {
        buttons.append((attr(e, kAXTitleAttribute) as? String) ?? (attr(e, kAXDescriptionAttribute) as? String) ?? "?")
    }
    for c in (attr(e, kAXChildrenAttribute) as? [AXUIElement]) ?? [] { walk(c, &fields, &buttons, depth: depth + 1) }
}
func frame(_ w: AXUIElement) -> [String: Double] {
    var origin = CGPoint.zero, size = CGSize.zero
    if let v = attr(w, kAXPositionAttribute) { AXValueGetValue(v as! AXValue, .cgPoint, &origin) }
    if let v = attr(w, kAXSizeAttribute) { AXValueGetValue(v as! AXValue, .cgSize, &size) }
    return ["x": Double(origin.x), "y": Double(origin.y), "w": Double(size.width), "h": Double(size.height)]
}
for w in (attr(root, kAXWindowsAttribute) as? [AXUIElement]) ?? [] {
    var f: [[String: Any]] = []; var b: [String] = []
    walk(w, &f, &b)
    out.append(["title": attr(w, kAXTitleAttribute) as? String ?? "", "frame": frame(w), "fields": f, "buttons": b])
}
FileHandle.standardOutput.write(try! JSONSerialization.data(withJSONObject: out))
