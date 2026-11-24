// Ported to e2e/native/kh (real-e2e Issue 04); deleted with the smoke in real-e2e Issue 20.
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
// Usage: ax window <CoreGraphics id> move <x> <y> | close | focus | minimize | unminimize | minimized | title:
// acts on that one window, whatever app owns it, and prints ok, failed or not found
// (minimized prints true or false, title its title). The owner's own windows of the same app are never
// addressed by an app's "window 1". focus raises the window, makes it its app's main
// window and brings the app to the front.
if bid == "window", CommandLine.arguments.count >= 4, let id = CGWindowID(CommandLine.arguments[2]) {
    let args = CommandLine.arguments
    // A minimized Terminal window is missing from the single-window query but
    // still in the full list, so that is the fallback.
    let info = (CGWindowListCopyWindowInfo([.optionIncludingWindow], id) as? [[String: Any]])?.first
        ?? (CGWindowListCopyWindowInfo([.optionAll], kCGNullWindowID) as? [[String: Any]])?
            .first { ($0[kCGWindowNumber as String] as? CGWindowID) == id }
    guard let pid = info?[kCGWindowOwnerPID as String] as? pid_t else { print("not found"); exit(1) }
    let owner = AXUIElementCreateApplication(pid)
    let windows = (attr(owner, kAXWindowsAttribute) as? [AXUIElement]) ?? []
    guard let w = windows.first(where: { var wid: CGWindowID = 0; return _AXUIElementGetWindow($0, &wid) == .success && wid == id })
    else { print("not found"); exit(1) }
    func set(_ e: AXUIElement, _ a: String, _ v: AnyObject) -> Bool { AXUIElementSetAttributeValue(e, a as CFString, v) == .success }
    var ok = false
    switch args[3] {
    case "move" where args.count == 6:
        var p = CGPoint(x: Double(args[4]) ?? 0, y: Double(args[5]) ?? 0)
        ok = set(w, kAXPositionAttribute, AXValueCreate(.cgPoint, &p)!)
    case "close":
        if let b = attr(w, kAXCloseButtonAttribute) { ok = AXUIElementPerformAction(b as! AXUIElement, kAXPressAction as CFString) == .success }
    case "focus":
        ok = AXUIElementPerformAction(w, kAXRaiseAction as CFString) == .success
        _ = set(w, kAXMainAttribute, kCFBooleanTrue)
        ok = set(owner, kAXFrontmostAttribute, kCFBooleanTrue) && ok
    case "minimize", "unminimize":
        ok = set(w, kAXMinimizedAttribute, args[3] == "minimize" ? kCFBooleanTrue : kCFBooleanFalse)
    case "minimized":
        print((attr(w, kAXMinimizedAttribute) as? Bool) == true); exit(0)
    case "title":
        print(attr(w, kAXTitleAttribute) as? String ?? ""); exit(0)
    default: break
    }
    print(ok ? "ok" : "failed"); exit(ok ? 0 : 1)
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
