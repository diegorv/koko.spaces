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
