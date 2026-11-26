import CoreGraphics
import Foundation

// The first layer of the Herdr guard (spec, Safety): which keys kh may post, decided from plain values so
// `selftest` covers every rule. Herdr may be moved and snapped, but no key other than koko's own global
// hotkeys ever reaches it, and neither Herdr nor T3 Code is ever focused or closed (owner decision 1).

/// The owner's apps no input may reach.
let protectedBundles: Set<String> = ["dev.herdr.app", "dev.herdr.core", "com.t3tools.t3code"]

func isProtected(bundle: String?) -> Bool {
    bundle.map(protectedBundles.contains) ?? false
}

/// The AX system-wide focused element, read right before a post.
struct FocusedElement: Equatable {
    let pid: pid_t
    let bundle: String?
    let role: String?
    let subrole: String?
    /// The CG id of the element's window, when AX names one.
    let window: CGWindowID?
    let windowTitle: String?

    var json: [String: Any] {
        [
            "pid": Int(pid), "bundle": orNull(bundle), "role": orNull(role), "subrole": orNull(subrole),
            "window": orNull(window.map { Int($0) }), "windowTitle": orNull(windowTitle),
        ]
    }
}

/// Where a `keys post` must land.
enum KeyTarget: Equatable {
    /// The focused element must be in this window.
    case window(CGWindowID)
    /// One of koko's ⌃⌥⌘ hotkeys, which koko consumes whatever is in front.
    case global
    /// An app shortcut posted to that pid only, optionally also checking the focused window.
    case pid(pid_t, window: CGWindowID?)
}

enum Verdict: Equatable {
    case allow
    case usage(String)
    /// One of kh's refusal codes.
    case refuse(String)
}

/// Whether `keys post` may post `combo` now, given what has the focus.
func postVerdict(combo: Combo, target: KeyTarget, focused: FocusedElement?, pidBundle: String?) -> Verdict {
    // The spec forbids Return and Esc through the HID tap; a prompt takes them pid-posted (`prompt-key`).
    if combo.isReturnOrEsc { return .refuse("hid_return_esc") }
    var expected: CGWindowID?
    switch target {
    case .global:
        return combo.isGlobal ? .allow : .refuse("not_global")
    case .window(let id):
        expected = id
    case .pid(_, let window):
        if isProtected(bundle: pidBundle) { return .refuse("protected_pid") }
        // Carbon hotkeys never see a pid-posted event, so such a post could only reach the app.
        if combo.isGlobal { return .usage("a pid-posted combo cannot carry ctrl+alt+cmd: koko's hotkeys never see it") }
        expected = window
    }
    guard let focused else { return .refuse("focus_unreadable") }
    if isProtected(bundle: focused.bundle) { return .refuse("protected_focus") }
    if let expected, focused.window != expected { return .refuse("focus_mismatch") }
    return .allow
}

/// The focus `keys post` checks: the focused element, or, when no element holds it (a window with no
/// focusable view, such as KokoE2EWindow), the front app's focused window. The front app's bundle is what
/// the protected-app check reads either way.
func effectiveFocus<T>(element: T?, frontWindow: @autoclosure () -> T?) -> T? {
    element ?? frontWindow()
}

/// The app `keys post` sets `AXManualAccessibility` on before reading the focus again: the target's app, when
/// the first read named no focus. Chromium (Electron) exposes its AX focus only after a client sets it (live
/// run 2, run 5: VS Code). Never a protected app, since T3 Code is Electron and no write may reach it.
func manualAccessibilityPid(targetPid: pid_t?, bundle: String?, focused: FocusedElement?) -> pid_t? {
    guard focused == nil, let targetPid, !isProtected(bundle: bundle) else { return nil }
    return targetPid
}

/// When AX names no focus at all, the CG list's stand-in: the expected window, when it is the front app's
/// first visible layer-0 window front to back. Filtering by pid matters because another display's windows sit
/// in the same z-order. The stand-in carries the front app's bundle, so the protected-app check still reads it.
func cgFocus(expected: CGWindowID?, frontPid: pid_t?, frontBundle: String?, windows: [CGWin]) -> FocusedElement? {
    guard let expected, let frontPid,
        let front = windows.first(where: { $0.pid == frontPid && $0.layer == 0 && $0.onscreen && $0.alpha > 0 }),
        front.id == expected
    else { return nil }
    return FocusedElement(pid: frontPid, bundle: frontBundle, role: nil, subrole: nil, window: expected, windowTitle: nil)
}

/// The focus `keys post` checks and how it was read. `read` is "ax" or "cg", nil when no read named a focus.
struct PostFocus: Equatable {
    let focused: FocusedElement?
    let manualAccessibilitySet: Bool
    let read: String?
}

/// The reads before a post, in order: the AX focus; when it names nothing and an unreadable focus is the only
/// thing that refuses the post, `AXManualAccessibility` on the target's app and the AX focus again; then, still
/// with nothing, the CG stand-in for the expected window. The write lasts until the app quits (R3 S2-8), so a
/// post refused for any other reason never makes it.
func postFocus(
    combo: Combo, target: KeyTarget, pidBundle: String?, targetPid: pid_t?, targetBundle: String?,
    readAX: () -> FocusedElement?, setManualAccessibility: (pid_t) -> Bool, cgStandIn: (CGWindowID) -> FocusedElement?
) -> PostFocus {
    var focused = readAX()
    var manualSet = false
    if focused == nil, postVerdict(combo: combo, target: target, focused: nil, pidBundle: pidBundle) == .refuse("focus_unreadable"),
        let pid = manualAccessibilityPid(targetPid: targetPid, bundle: targetBundle, focused: nil)
    {
        manualSet = setManualAccessibility(pid)
        focused = readAX()
    }
    if let focused { return PostFocus(focused: focused, manualAccessibilitySet: manualSet, read: "ax") }
    let expected: CGWindowID?
    switch target {
    case .global: expected = nil
    case .window(let id): expected = id
    case .pid(_, let window): expected = window
    }
    guard let expected, let standIn = cgStandIn(expected) else { return PostFocus(focused: nil, manualAccessibilitySet: manualSet, read: nil) }
    return PostFocus(focused: standIn, manualAccessibilitySet: manualSet, read: "cg")
}

/// The first read that is koko's prompt. koko's prompt is a non-activating panel, so the system-wide read
/// names the front app (live run 1, Issue 23); koko's own app read comes first. Prompt keys are pid-posted to
/// koko, so trusting koko's own read cannot send them to another app.
func promptFocus(_ reads: [FocusedElement?], kokoPid: pid_t, title: String) -> FocusedElement? {
    reads.compactMap { $0 }.first { isPrompt($0, kokoPid: kokoPid, title: title) }
}

/// koko's prompt holds the keys: an AXTextField of koko's pid in the window titled `title`. The prompt is a
/// non-activating panel, so the front app stays whatever it was (R2 F5); only the focused element tells.
func isPrompt(_ focused: FocusedElement?, kokoPid: pid_t, title: String) -> Bool {
    guard let focused else { return false }
    return focused.role == "AXTextField" && focused.pid == kokoPid && focused.windowTitle == title
}

/// The only keys `prompt-key` posts.
func promptKeyCode(_ key: String) throws -> CGKeyCode {
    switch key {
    case "return": 36
    case "esc": 53
    default: throw KhExit.usage("prompt-key takes return or esc, not \(key)")
    }
}

/// Someone else touched the Mac during this call (R3 S2-6): the HID idle time is shorter than the time since
/// kh's own last post by more than 0.3 s. It holds whether or not kh's synthetic events reset the counter.
func ownerInputSeen(hidIdleS: Double, sinceOwnPostS: Double) -> Bool {
    hidIdleS < sinceOwnPostS - 0.3
}
