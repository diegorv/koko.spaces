import AppKit
import ApplicationServices
import CoreGraphics
import Foundation

// `kh windows`: the CG window list and AX reads and writes, always by CG id, never by an app's "window 1",
// which may be the owner's (a port of scripts/smoke/probe.swift's windows and scripts/smoke/ax.swift).

@_silgen_name("_AXUIElementGetWindow")
private func _AXUIElementGetWindow(_ element: AXUIElement, _ id: UnsafeMutablePointer<CGWindowID>) -> AXError

/// One entry of the CG window list.
struct CGWin {
    let id: CGWindowID
    let pid: pid_t
    let layer: Int
    let onscreen: Bool
    let alpha: Double
    let frame: CGRect

    var json: [String: Any] {
        [
            "id": Int(id), "pid": Int(pid), "bundle": orNull(bundleOf(pid)), "layer": layer, "onscreen": onscreen,
            "alpha": alpha, "frame": rectJSON(frame),
        ]
    }
}

private func cgWin(_ d: [String: Any]) -> CGWin? {
    guard let id = d[kCGWindowNumber as String] as? CGWindowID, let pid = d[kCGWindowOwnerPID as String] as? pid_t,
        let bounds = d[kCGWindowBounds as String] as? NSDictionary, let frame = CGRect(dictionaryRepresentation: bounds as CFDictionary)
    else { return nil }
    return CGWin(
        id: id, pid: pid, layer: d[kCGWindowLayer as String] as? Int ?? 0,
        onscreen: d[kCGWindowIsOnscreen as String] as? Bool ?? false, alpha: d[kCGWindowAlpha as String] as? Double ?? 1,
        frame: frame)
}

/// The whole list, front to back.
func cgWindows(onScreenOnly: Bool = false) -> [CGWin] {
    let options: CGWindowListOption = onScreenOnly ? [.optionOnScreenOnly, .excludeDesktopElements] : [.optionAll, .excludeDesktopElements]
    let list = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] ?? []
    return list.compactMap(cgWin)
}

/// One window by id. A minimized Terminal window is missing from the single-window query but still in the
/// full list, so that is the fallback (`ax.swift:27-31`).
func cgWindow(_ id: CGWindowID) -> CGWin? {
    let single = (CGWindowListCopyWindowInfo([.optionIncludingWindow], id) as? [[String: Any]])?.compactMap(cgWin).first { $0.id == id }
    return single ?? cgWindows().first { $0.id == id }
}

/// The topmost on-screen layer-0 window containing `point`.
func topWindow(at point: CGPoint) -> CGWin? {
    cgWindows(onScreenOnly: true).first { $0.layer == 0 && $0.alpha > 0 && $0.frame.contains(point) }
}

func activeDisplayBounds() -> [CGRect] {
    var count: UInt32 = 0
    guard CGGetActiveDisplayList(0, nil, &count) == .success, count > 0 else { return [] }
    var ids = [CGDirectDisplayID](repeating: 0, count: Int(count))
    guard CGGetActiveDisplayList(count, &ids, &count) == .success else { return [] }
    return ids.prefix(Int(count)).map(CGDisplayBounds)
}

private var bundles: [pid_t: String?] = [:]

/// The bundle id of a pid's app. When `NSRunningApplication` gives none, the id of the innermost bundle around
/// the process's executable: in one live run a whole `windows list` call got none for every pid, cause unknown
/// (e2e-kh-bundle Issue 01), and koko's untracked border then lost the id the desk oracle skips it by.
func bundleOf(_ pid: pid_t) -> String? {
    if let known = bundles[pid] { return known }
    let bundle =
        NSRunningApplication(processIdentifier: pid)?.bundleIdentifier
        ?? executablePath(pid).flatMap(enclosingBundle(ofExecutable:)).flatMap { Bundle(path: $0)?.bundleIdentifier }
    bundles[pid] = bundle
    return bundle
}

/// Read from the kernel, not from `NSRunningApplication.executableURL`, which may fail with the bundle id.
private func executablePath(_ pid: pid_t) -> String? {
    var path = [CChar](repeating: 0, count: 4 * Int(MAXPATHLEN))
    guard proc_pidpath(pid, &path, UInt32(path.count)) > 0 else { return nil }
    return path.withUnsafeBufferPointer { String(cString: $0.baseAddress!) }
}

/// The innermost `.app`, `.appex` or `.xpc` folder around an executable, so a helper app, an app extension or an
/// XPC service gives its own, as `NSRunningApplication` does; nil outside any.
func enclosingBundle(ofExecutable path: String) -> String? {
    let folders = path.split(separator: "/", omittingEmptySubsequences: false).dropLast()
    let suffixes = [".app", ".appex", ".xpc"]
    guard let bundle = folders.lastIndex(where: { folder in suffixes.contains { folder.hasSuffix($0) } }) else { return nil }
    return folders[...bundle].joined(separator: "/")
}

// MARK: AX helpers

func attr(_ e: AXUIElement, _ name: String) -> AnyObject? {
    var v: AnyObject?
    return AXUIElementCopyAttributeValue(e, name as CFString, &v) == .success ? v : nil
}

func setAttr(_ e: AXUIElement, _ name: String, _ value: AnyObject) -> Bool {
    AXUIElementSetAttributeValue(e, name as CFString, value) == .success
}

/// `value` as an AX element, when it is one.
func element(_ value: AnyObject?) -> AXUIElement? {
    guard let value, CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
    return (value as! AXUIElement)
}

func elements(_ value: AnyObject?) -> [AXUIElement] {
    (value as? [AnyObject] ?? []).compactMap(element)
}

/// An app's AX element, with a short messaging timeout so a hung app costs about a second (SW-6).
func appElement(_ pid: pid_t) -> AXUIElement {
    let app = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(app, 1.0)
    return app
}

func axWindowID(_ w: AXUIElement) -> CGWindowID? {
    var id: CGWindowID = 0
    return _AXUIElementGetWindow(w, &id) == .success && id != 0 ? id : nil
}

func axFrame(_ e: AXUIElement) -> CGRect? {
    var origin = CGPoint.zero
    var size = CGSize.zero
    guard let p = attr(e, kAXPositionAttribute), let s = attr(e, kAXSizeAttribute),
        CFGetTypeID(p) == AXValueGetTypeID(), CFGetTypeID(s) == AXValueGetTypeID(),
        AXValueGetValue(p as! AXValue, .cgPoint, &origin), AXValueGetValue(s as! AXValue, .cgSize, &size)
    else { return nil }
    return CGRect(origin: origin, size: size)
}

/// The AX window with CG id `id`, and its CG entry.
func axWindow(for id: CGWindowID) -> (AXUIElement, CGWin)? {
    guard let info = cgWindow(id) else { return nil }
    let w = elements(attr(appElement(info.pid), kAXWindowsAttribute)).first { axWindowID($0) == id }
    return w.map { ($0, info) }
}

/// The system-wide focused element and its window, or the front app's focused window when no element holds
/// the focus (`effectiveFocus`); nil when AX cannot say.
func readFocused() -> (FocusedElement, AXUIElement)? {
    let system = AXUIElementCreateSystemWide()
    AXUIElementSetMessagingTimeout(system, 1.0)
    return effectiveFocus(
        element: element(attr(system, kAXFocusedUIElementAttribute)).flatMap(focusRead),
        frontWindow: element(attr(system, kAXFocusedApplicationAttribute)).flatMap { element(attr($0, kAXFocusedWindowAttribute)) }.flatMap(focusRead))
}

/// The focused element of one app, as that app keeps it; a non-activating panel's field shows here.
func readFocused(inApp pid: pid_t) -> (FocusedElement, AXUIElement)? {
    let app = appElement(pid)
    AXUIElementSetMessagingTimeout(app, 1.0)
    return element(attr(app, kAXFocusedUIElementAttribute)).flatMap(focusRead)
}

/// What one focused AX element tells: its pid, bundle, role and window.
private func focusRead(_ focused: AXUIElement) -> (FocusedElement, AXUIElement)? {
    var pid: pid_t = 0
    guard AXUIElementGetPid(focused, &pid) == .success else { return nil }
    let role = attr(focused, kAXRoleAttribute) as? String
    let window = role == kAXWindowRole ? focused : element(attr(focused, kAXWindowAttribute))
    let info = FocusedElement(
        pid: pid, bundle: bundleOf(pid), role: role, subrole: attr(focused, kAXSubroleAttribute) as? String,
        window: window.flatMap(axWindowID), windowTitle: window.flatMap { attr($0, kAXTitleAttribute) as? String })
    return (info, focused)
}

/// `cgFocus` over the on-screen CG list and NSWorkspace's front app.
func readCGFocus(expected: CGWindowID) -> FocusedElement? {
    let front = NSWorkspace.shared.frontmostApplication
    return cgFocus(expected: expected, frontPid: front?.processIdentifier, frontBundle: front.flatMap { bundleOf($0.processIdentifier) }, windows: cgWindows(onScreenOnly: true))
}

/// The front app and its focused window, as `ax focused` read them.
private func frontApp() -> (app: NSRunningApplication?, window: CGWindowID?) {
    let front = NSWorkspace.shared.frontmostApplication
    let window = front.flatMap { element(attr(appElement($0.processIdentifier), kAXFocusedWindowAttribute)) }.flatMap(axWindowID)
    return (front, window)
}

/// With `pid`, `appElement` is that app's own focused element (`readFocused(inApp:)`).
private func focusedJSON(pid: pid_t? = nil) -> [String: Any] {
    let (app, window) = frontApp()
    var out: [String: Any] = [
        "app": orNull(app?.localizedName), "bundle": orNull(app.flatMap { bundleOf($0.processIdentifier) }), "pid": orNull(app.map { Int($0.processIdentifier) }),
        "window": orNull(window.map { Int($0) }), "element": orNull(readFocused()?.0.json),
    ]
    if let pid { out["appElement"] = orNull(readFocused(inApp: pid)?.0.json) }
    return out
}

private func notFound(_ id: CGWindowID) -> KhExit {
    .failed("not found", detail: ["id": Int(id)])
}

/// The AX window `argv[0]` names, for the subcommands that take one id and nothing else.
private func oneWindow(_ argv: [String], valued: Set<String> = []) throws -> (AXUIElement, CGWin, Args) {
    let a = try Args(argv, valued: valued)
    let id = try parseWindowID(try a.exactly(1, "one window id")[0])
    guard let (w, info) = axWindow(for: id) else { throw notFound(id) }
    return (w, info, a)
}

private func refuseProtected(_ info: CGWin) throws {
    let bundle = bundleOf(info.pid)
    if isProtected(bundle: bundle) {
        throw KhExit.refused("protected_window", detail: ["id": Int(info.id), "bundle": orNull(bundle)])
    }
}

private func checked(_ ok: Bool, _ detail: Any = NSNull()) throws -> [String: Any] {
    guard ok else { throw KhExit.failed("failed", detail: detail) }
    return ["ok": true]
}

// MARK: Subcommands

func windowsCommand(_ argv: [String]) throws -> [String: Any] {
    guard let sub = argv.first else { throw KhExit.usage("kh windows needs a subcommand\n\(usageText)") }
    let rest = Array(argv.dropFirst())
    switch sub {
    case "list": return try windowsList(rest)
    case "frame": return try windowsFrame(rest)
    case "set-frame": return try windowsSetFrame(rest)
    case "focus": return try windowsFocus(rest)
    case "close":
        let (w, info, _) = try oneWindow(rest)
        try refuseProtected(info)
        guard let button = element(attr(w, kAXCloseButtonAttribute)) else { throw KhExit.failed("failed", detail: "no close button") }
        return try checked(AXUIElementPerformAction(button, kAXPressAction as CFString) == .success)
    case "minimize", "unminimize":
        let (w, _, _) = try oneWindow(rest)
        return try checked(setAttr(w, kAXMinimizedAttribute, sub == "minimize" ? kCFBooleanTrue : kCFBooleanFalse))
    case "title":
        let (w, _, _) = try oneWindow(rest)
        return ["title": attr(w, kAXTitleAttribute) as? String ?? ""]
    case "focused":
        let a = try Args(rest, valued: ["pid"])
        _ = try a.exactly(0, "no arguments")
        return focusedJSON(pid: try a.int("pid").map { pid_t($0) })
    case "controls": return try windowsControls(rest)
    case "press": return try windowsPress(rest)
    case "texts": return try windowsTexts(rest)
    case "grab": return try windowsGrab(rest)
    default: throw KhExit.usage("unknown subcommand windows \(sub)\n\(usageText)")
    }
}

private func windowsList(_ argv: [String]) throws -> [String: Any] {
    let a = try Args(argv, valued: ["pid"], bare: ["titles"])
    _ = try a.exactly(0, "only options")
    let pid = try a.values["pid"].map(parsePid)
    let list = cgWindows().filter { pid == nil || $0.pid == pid }
    var titles: [CGWindowID: String] = [:]
    if a.has("titles") {
        for p in Set(list.map(\.pid)) {
            for w in elements(attr(appElement(p), kAXWindowsAttribute)) {
                if let id = axWindowID(w), let title = attr(w, kAXTitleAttribute) as? String { titles[id] = title }
            }
        }
    }
    return [
        "windows": list.map { w -> [String: Any] in
            var j = w.json
            if a.has("titles") { j["title"] = orNull(titles[w.id]) }
            return j
        }
    ]
}

private func windowsFrame(_ argv: [String]) throws -> [String: Any] {
    let a = try Args(argv)
    let id = try parseWindowID(try a.exactly(1, "one window id")[0])
    guard let info = cgWindow(id) else { throw notFound(id) }
    let w = axWindow(for: id)?.0
    return [
        "id": Int(id), "frame": rectJSON(w.flatMap(axFrame) ?? info.frame),
        "minimized": orNull(w.flatMap { attr($0, kAXMinimizedAttribute) as? Bool }), "axFound": w != nil,
    ]
}

private func windowsSetFrame(_ argv: [String]) throws -> [String: Any] {
    let a = try Args(argv)
    guard a.operands.count == 3 || a.operands.count == 5 else { throw KhExit.usage("set-frame takes <cg> x y [w h]") }
    let id = try parseWindowID(a.operands[0])
    let numbers = try a.operands.dropFirst().map { text -> Double in
        guard let n = Double(text), n.isFinite else { throw KhExit.usage("set-frame takes numbers, not \(text)") }
        return n
    }
    guard let (w, _) = axWindow(for: id) else { throw notFound(id) }
    var origin = CGPoint(x: numbers[0], y: numbers[1])
    var ok = AXValueCreate(.cgPoint, &origin).map { setAttr(w, kAXPositionAttribute, $0) } ?? false
    if numbers.count == 4 {
        var size = CGSize(width: numbers[2], height: numbers[3])
        ok = (AXValueCreate(.cgSize, &size).map { setAttr(w, kAXSizeAttribute, $0) } ?? false) && ok
    }
    let frame: Any = axFrame(w).map(rectJSON) ?? NSNull()
    guard ok else { throw KhExit.failed("failed", detail: ["frame": frame]) }
    return ["ok": true, "frame": frame]
}

private func windowsFocus(_ argv: [String]) throws -> [String: Any] {
    let (w, info, a) = try oneWindow(argv, valued: ["cap-ms"])
    // Never focus Herdr or T3 Code (R3 S2-9): a focused protected app could take a key.
    try refuseProtected(info)
    let capMs = try a.int("cap-ms") ?? 2000
    let app = appElement(info.pid)
    _ = AXUIElementPerformAction(w, kAXRaiseAction as CFString)
    _ = setAttr(w, kAXMainAttribute, kCFBooleanTrue)
    _ = setAttr(app, kAXFrontmostAttribute, kCFBooleanTrue)
    let deadline = Date().addingTimeInterval(Double(capMs) / 1000)
    repeat {
        let (front, window) = frontApp()
        if front?.processIdentifier == info.pid && window == info.id { return ["ok": true, "focused": focusedJSON()] }
        usleep(50_000)
    } while Date() < deadline
    // Record only the identities needed to explain the failure. Titles and focused text are private.
    let (front, axWindow) = frontApp()
    let windows = cgWindows()
    let currentTarget = windows.first { $0.id == info.id }
    let frontCG = windows.first { $0.pid == front?.processIdentifier && $0.layer == 0 && $0.onscreen && $0.alpha > 0 }
    throw KhExit.failed("failed", detail: [
        "targetPID": Int(info.pid), "currentTargetPID": orNull(currentTarget.map { Int($0.pid) }),
        "frontPID": orNull(front.map { Int($0.processIdentifier) }), "axWindow": orNull(axWindow.map { Int($0) }),
        "cgWindow": orNull(frontCG.map { Int($0.id) }), "capMs": capMs,
    ])
}

private func controlsOf(_ w: AXUIElement) -> [String: Any] {
    var fields: [[String: Any]] = []
    var buttons: [String] = []
    func walk(_ e: AXUIElement, _ depth: Int) {
        if depth > 25 { return }
        let role = attr(e, kAXRoleAttribute) as? String ?? ""
        if role == kAXTextFieldRole {
            fields.append([
                "value": attr(e, kAXValueAttribute) as? String ?? "", "selected": attr(e, kAXSelectedTextAttribute) as? String ?? "",
                "focused": attr(e, kAXFocusedAttribute) as? Bool ?? false,
            ])
        } else if role == kAXButtonRole {
            buttons.append(buttonTitle(e) ?? "?")
        }
        for c in elements(attr(e, kAXChildrenAttribute)) { walk(c, depth + 1) }
    }
    walk(w, 0)
    return [
        "title": attr(w, kAXTitleAttribute) as? String ?? "", "frame": orNull(axFrame(w).map(rectJSON)), "fields": fields,
        "buttons": buttons,
    ]
}

private func buttonTitle(_ e: AXUIElement) -> String? {
    (attr(e, kAXTitleAttribute) as? String).flatMap { $0.isEmpty ? nil : $0 } ?? (attr(e, kAXDescriptionAttribute) as? String)
}

private func windowsControls(_ argv: [String]) throws -> [String: Any] {
    let a = try Args(argv, valued: ["pid"])
    _ = try a.exactly(0, "only options")
    let pid = try parsePid(try a.required("pid"))
    return ["windows": elements(attr(appElement(pid), kAXWindowsAttribute)).map(controlsOf)]
}

private func windowsPress(_ argv: [String]) throws -> [String: Any] {
    let a = try Args(argv, valued: ["pid", "window-title", "button"])
    _ = try a.exactly(0, "only options")
    let pid = try parsePid(try a.required("pid"))
    let windowTitle = try a.required("window-title")
    let title = try a.required("button")
    if isProtected(bundle: bundleOf(pid)) { throw KhExit.refused("protected_pid", detail: ["pid": Int(pid), "bundle": orNull(bundleOf(pid))]) }
    func find(_ e: AXUIElement, _ depth: Int) -> AXUIElement? {
        if depth > 25 { return nil }
        if (attr(e, kAXRoleAttribute) as? String) == kAXButtonRole, buttonTitle(e) == title { return e }
        for c in elements(attr(e, kAXChildrenAttribute)) {
            if let hit = find(c, depth + 1) { return hit }
        }
        return nil
    }
    for w in elements(attr(appElement(pid), kAXWindowsAttribute)) where (attr(w, kAXTitleAttribute) as? String) == windowTitle {
        if let button = find(w, 0) {
            return try checked(AXUIElementPerformAction(button, kAXPressAction as CFString) == .success)
        }
    }
    throw KhExit.failed("not found", detail: ["windowTitle": windowTitle, "button": title])
}

/// Every AXStaticText value in a window, in tree order.
private func staticTexts(_ w: AXUIElement) -> [String] {
    var out: [String] = []
    func walk(_ e: AXUIElement, _ depth: Int) {
        if depth > 25 { return }
        if (attr(e, kAXRoleAttribute) as? String) == kAXStaticTextRole, let v = attr(e, kAXValueAttribute) as? String { out.append(v) }
        for c in elements(attr(e, kAXChildrenAttribute)) { walk(c, depth + 1) }
    }
    walk(w, 0)
    return out
}

/// The HUD oracle's read (spec, Oracles): each window of the pid with its layer, frame, title and texts.
/// Telling the HUD from the zone overlay, both at layer 1000, is the oracle's job.
private func textWindows(_ pid: pid_t) -> [[String: Any]] {
    let cg = Dictionary(cgWindows().filter { $0.pid == pid }.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
    return elements(attr(appElement(pid), kAXWindowsAttribute)).map { w in
        let id = axWindowID(w)
        let info = id.flatMap { cg[$0] }
        return [
            "id": orNull(id.map { Int($0) }), "layer": orNull(info?.layer), "frame": orNull((axFrame(w) ?? info?.frame).map(rectJSON)),
            "title": attr(w, kAXTitleAttribute) as? String ?? "", "texts": staticTexts(w),
        ]
    }
}

private func windowsTexts(_ argv: [String]) throws -> [String: Any] {
    let a = try Args(argv, valued: ["pid", "watch-ms", "every-ms"])
    _ = try a.exactly(0, "only options")
    let pid = try parsePid(try a.required("pid"))
    guard let watchMs = try a.int("watch-ms") else { return ["windows": textWindows(pid)] }
    let everyMs = try a.int("every-ms") ?? 50
    guard watchMs > 0, everyMs > 0 else { throw KhExit.usage("--watch-ms and --every-ms must be positive") }
    // The HUD lives 2.2 s plus a 0.35 s fade, too short for a spawn per read, so the poll runs in-process.
    var seen: [[String: Any]] = []
    var known: Set<String> = []
    let deadline = Date().addingTimeInterval(Double(watchMs) / 1000)
    var windows: [[String: Any]] = []
    repeat {
        windows = textWindows(pid)
        for w in windows {
            for text in w["texts"] as? [String] ?? [] where known.insert(text).inserted {
                seen.append(["text": text, "at": epochMs(), "window": w["id"] ?? NSNull(), "layer": w["layer"] ?? NSNull(), "frame": w["frame"] ?? NSNull()])
            }
        }
        usleep(useconds_t(everyMs * 1000))
    } while Date() < deadline
    return ["windows": windows, "seen": seen]
}
