import ApplicationServices
import CoreGraphics
import Foundation

// `kh windows grab`: a point a drag may start from (D1 §2b, D3 item 1). It hit-tests candidates by AX and
// returns none rather than guessing, because a press on a tab, a button or a text field would act on the
// owner's app. The candidate order and the filter are pure, so `selftest` covers them.

enum GrabEdge: String {
    case left, right, top, bottom
}

enum GrabKind: Equatable {
    case titlebar
    case edge(GrabEdge)
}

func parseGrabKind(_ text: String) throws -> GrabKind {
    if text == "titlebar" { return .titlebar }
    if text.hasPrefix("edge:"), let edge = GrabEdge(rawValue: String(text.dropFirst("edge:".count))) { return .edge(edge) }
    throw KhExit.usage("--kind takes titlebar or edge:left|right|top|bottom, not \(text)")
}

/// Title-bar candidates: the close button's line first, then 6, 12 and 20 pt below the top; on each line x
/// at 50, 35, 65, 20 and 80 % of the width.
func titlebarCandidates(frame: CGRect, closeMidY: CGFloat?) -> [CGPoint] {
    let ys = (closeMidY.map { [$0] } ?? []) + [6, 12, 20].map { frame.minY + $0 }
    let xs = [0.5, 0.35, 0.65, 0.2, 0.8].map { frame.minX + frame.width * $0 }
    return ys.flatMap { y in xs.map { CGPoint(x: $0, y: y) } }
}

/// 2 pt inside `edge`, at the middle of the part of it on the display the window overlaps most; nil when
/// the edge is on no display.
func edgeCandidate(frame: CGRect, edge: GrabEdge, displays: [CGRect]) -> CGPoint? {
    let overlap = { (d: CGRect) -> CGFloat in
        let i = d.intersection(frame)
        return i.isNull ? 0 : i.width * i.height
    }
    guard let display = displays.max(by: { overlap($0) < overlap($1) }), overlap(display) > 0 else { return nil }
    let visible = display.intersection(frame)
    switch edge {
    case .left: return CGPoint(x: frame.minX + 2, y: visible.midY)
    case .right: return CGPoint(x: frame.maxX - 2, y: visible.midY)
    case .top: return CGPoint(x: visible.midX, y: frame.minY + 2)
    case .bottom: return CGPoint(x: visible.midX, y: frame.maxY - 2)
    }
}

/// An element between the hit element and its window.
struct Ancestor {
    var role: String?
    var hasPress: Bool
}

/// What AX and the CG list say is at one candidate point.
struct HitInfo {
    var role: String?
    var subrole: String?
    var hasPress: Bool
    /// From the hit element up to, not including, its window.
    var ancestors: [Ancestor]
    /// The CG id of the hit element's window.
    var elementWindow: CGWindowID?
    /// The topmost layer-0 CG window at the point.
    var topWindow: CGWindowID?
}

/// Roles a press would act on.
let controlRoles: Set<String> = [
    "AXButton", "AXRadioButton", "AXTab", "AXTabGroup", "AXPopUpButton", "AXMenuButton", "AXTextField",
    "AXTextArea", "AXCheckBox", "AXLink", "AXComboBox", "AXSlider",
]
/// The window itself, its title, a toolbar or a group; anything else is not known to be a title bar.
let grabbableRoles: Set<String> = ["AXWindow", "AXStaticText", "AXToolbar", "AXGroup"]

/// nil when a drag may start at the point, else why not.
func grabVerdict(target: CGWindowID, hit: HitInfo) -> String? {
    guard let top = hit.topWindow else { return "no window on top" }
    if top != target { return "window \(top) on top" }
    if hit.elementWindow != target { return "element of window \(hit.elementWindow.map(String.init) ?? "none")" }
    let role = hit.role ?? "no role"
    if controlRoles.contains(role) { return "control \(role)" }
    if hit.hasPress { return "offers AXPress" }
    for a in hit.ancestors {
        if let r = a.role, controlRoles.contains(r) { return "inside \(r)" }
        if a.hasPress { return "inside an element with AXPress" }
    }
    return grabbableRoles.contains(role) ? nil : "role \(role)"
}

/// The first safe candidate wins.
func firstSafe(_ verdicts: [String?]) -> Int? {
    verdicts.firstIndex { $0 == nil }
}

private func hitInfo(at point: CGPoint) -> HitInfo {
    var info = HitInfo(role: nil, subrole: nil, hasPress: false, ancestors: [], elementWindow: nil, topWindow: topWindow(at: point)?.id)
    var hit: AXUIElement?
    let system = AXUIElementCreateSystemWide()
    AXUIElementSetMessagingTimeout(system, 1.0)
    guard AXUIElementCopyElementAtPosition(system, Float(point.x), Float(point.y), &hit) == .success, let hit else { return info }
    info.role = attr(hit, kAXRoleAttribute) as? String
    info.subrole = attr(hit, kAXSubroleAttribute) as? String
    info.hasPress = offersPress(hit)
    if info.role == kAXWindowRole {
        info.elementWindow = axWindowID(hit)
        return info
    }
    info.elementWindow = element(attr(hit, kAXWindowAttribute)).flatMap(axWindowID)
    var current = element(attr(hit, kAXParentAttribute))
    var depth = 0
    while let e = current, depth < 30 {
        let role = attr(e, kAXRoleAttribute) as? String
        if role == kAXWindowRole || role == kAXApplicationRole { break }
        info.ancestors.append(Ancestor(role: role, hasPress: offersPress(e)))
        current = element(attr(e, kAXParentAttribute))
        depth += 1
    }
    return info
}

private func offersPress(_ e: AXUIElement) -> Bool {
    var names: CFArray?
    guard AXUIElementCopyActionNames(e, &names) == .success, let list = names as? [String] else { return false }
    return list.contains(kAXPressAction)
}

func windowsGrab(_ argv: [String]) throws -> [String: Any] {
    let a = try Args(argv, valued: ["kind"], bare: ["electron"])
    let id = try parseWindowID(try a.exactly(1, "one window id")[0])
    let kind = try parseGrabKind(try a.required("kind"))
    guard let (window, info) = axWindow(for: id) else { throw KhExit.failed("not found", detail: ["id": Int(id)]) }
    var manualSet = false
    if a.has("electron") {
        // A write to an owner app, which the report must list (R3 S2-8).
        manualSet = setAttr(appElement(info.pid), "AXManualAccessibility", kCFBooleanTrue)
    }
    let frame = axFrame(window) ?? info.frame
    var candidates: [CGPoint]
    switch kind {
    case .titlebar:
        let close = element(attr(window, kAXCloseButtonAttribute)).flatMap(axFrame)
        candidates = titlebarCandidates(frame: frame, closeMidY: close?.midY)
    case .edge(let edge):
        candidates = edgeCandidate(frame: frame, edge: edge, displays: activeDisplayBounds()).map { [$0] } ?? []
    }
    var tried: [[String: Any]] = []
    for p in candidates {
        let hit = hitInfo(at: p)
        let verdict = grabVerdict(target: id, hit: hit)
        tried.append([
            "x": Double(p.x), "y": Double(p.y), "role": orNull(hit.role), "subrole": orNull(hit.subrole),
            "topWindow": orNull(hit.topWindow.map { Int($0) }), "verdict": verdict ?? "ok",
        ])
        if verdict == nil {
            return ["point": pointJSON(p), "role": orNull(hit.role), "subrole": orNull(hit.subrole), "tried": tried, "manualAccessibilitySet": manualSet]
        }
    }
    return ["point": NSNull(), "role": NSNull(), "subrole": NSNull(), "tried": tried, "manualAccessibilitySet": manualSet]
}
