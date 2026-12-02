import CoreGraphics
import Foundation

// `kh selftest`: the pure tables, run in the binary the suite uses. It posts no event and reads no window,
// which is why the relay build may run it.

/// The rows run so far and the ones that failed.
private struct Table {
    var cases = 0
    var failed: [[String: Any]] = []

    mutating func expect<T: Equatable>(_ name: String, _ expected: T, _ actual: T) {
        cases += 1
        if expected != actual {
            failed.append(["name": name, "expected": String(describing: expected), "actual": String(describing: actual)])
        }
    }

    /// A row whose call must throw a usage error.
    mutating func expectUsage(_ name: String, _ call: () throws -> Any) {
        var actual = "no error"
        do {
            actual = "returned \(try call())"
        } catch KhExit.usage {
            actual = "usage"
        } catch {
            actual = "\(error)"
        }
        expect(name, "usage", actual)
    }

    /// The outcome of a call as `ok` or `usage`, for rows that compare either.
    func outcome(_ call: () throws -> Any) -> String {
        do {
            _ = try call()
            return "ok"
        } catch KhExit.usage {
            return "usage"
        } catch {
            return "\(error)"
        }
    }
}

private let combos = "combos parse to the ANSI key code and flags: digits by position, F1–F9 by key code, arrows and grave"
private let fnFlag = "an F-key combo posts with the secondary-fn flag; a letter or digit combo does not"
private let badCombos = "a combo with an unknown key, a repeated modifier or no key is a usage error"
private let globals = "--global accepts a combo only when it carries ctrl, alt and cmd"
private let returnEsc = "keys post refuses return and esc, and prompt-key accepts only them"
private let focusRule =
    "a focused element of a protected bundle refuses a non-global key, an unreadable focused element refuses it too, and a global key passes either way"
private let manualRule =
    "an unreadable focus turns on the target app's AX tree (Electron) once, never for a readable focus, a global key or a protected app"
private let cgFocusRule =
    "with no AX focus, the expected window stands in when it is the front app's first visible layer-0 window in CG order, and never otherwise"
private let postFocusRule =
    "keys post reads AX, writes AXManualAccessibility only when an unreadable focus alone refuses the post and reads AX again, then lets the CG stand-in in only for an expected window"
private let promptRule = "the prompt check passes only for an AXTextField of koko's pid in a window with the given title"
private let pidRule = "a pid-posted combo is refused for a protected pid and for any combo with ctrl, alt and cmd"
private let grabRule =
    "grab candidates come in order, and a control, a tab, an element with AXPress or another window on top is refused; no safe candidate gives no point"
private let dragRule = "a drag plan steps 6 pt first, then at most 8 pt, and ends exactly on the target"
private let paceRule =
    "drag step i ends at i+1 step-ms from the first step: its window reads start that read cost before its end, and an overrun step sleeps nothing"
private let followRule =
    "the window follows when its origin moved by the cursor's delta, give or take the last step and 2 pt, after 3 steps, and an edge drag needs a size change over 2 pt"
private let edgeCheckRule =
    "an edge drag checks its resize at the first step from step 3 that ends 48 ms (3 default steps) after the first dragged step, else at the last step"
private let lateResizeRule =
    "an edge drag that read no resize waits up to 300 ms with no event posted, and goes on as soon as a read shows the window resized over 2 pt, else gives up"
private let neighbourRule =
    "an edge drag's neighbours are the other layer-0 windows within 6 pt of the press, and one listed before the target is in front of it"
private let ownerRule =
    "owner input is seen when HID idle is shorter than the time since kh's own last post by more than 0.3 s, and never when it is longer"
private let phaseRule = "a shift phase list parses, and a phase shorter than 150 ms is a usage error"
private let allowProtectedRule = "--allow-protected is accepted by mouse drag only"
private let usageRule = "the usage text lists every subcommand"
private let displayRule = "an AppKit frame becomes a CG frame with the main display's height"
private let activateRule = "kh app refuses to activate a protected bundle"
private let dockRule = "a dock click refuses a point whose topmost window is not the Dock's"
private let dockItemRule = "a dock click refuses a point whose Dock item is not the expected one or is a protected app's"
private let enclosingBundleRule =
    "an executable's bundle is the innermost .app, .appex or .xpc folder that encloses it, and a binary outside any has none"

extension HitInfo {
    fileprivate func changed(_ change: (inout HitInfo) -> Void) -> HitInfo {
        var copy = self
        change(&copy)
        return copy
    }
}

private func combo(_ text: String) -> String {
    guard let c = try? parseCombo(text) else { return "usage" }
    return "\(c.keyCode) \(c.modifiers.map(\.rawValue).joined(separator: "+"))"
}

private func verdict(_ text: String, _ target: KeyTarget, focused: FocusedElement?, pidBundle: String? = nil) -> Verdict {
    guard let c = try? parseCombo(text) else { return .usage("combo") }
    return postVerdict(combo: c, target: target, focused: focused, pidBundle: pidBundle)
}

/// `postFocus` with scripted reads: the calls in order, then the read label and whether the write was set.
private func focusRun(
    _ text: String, _ target: KeyTarget, pidBundle: String? = nil, targetPid: pid_t? = 600, targetBundle: String? = "com.microsoft.VSCode",
    ax: [FocusedElement?], cg: FocusedElement? = nil
) -> String {
    guard let c = try? parseCombo(text) else { return "usage" }
    var calls: [String] = []
    var axReads = ax
    let r = postFocus(
        combo: c, target: target, pidBundle: pidBundle, targetPid: targetPid, targetBundle: targetBundle,
        readAX: {
            calls.append("ax")
            return axReads.isEmpty ? nil : axReads.removeFirst()
        },
        setManualAccessibility: {
            calls.append("write \($0)")
            return true
        },
        cgStandIn: {
            calls.append("cg \($0)")
            return cg
        })
    return "\(calls.joined(separator: ",")) -> \(r.read ?? "none") set=\(r.manualAccessibilitySet) window=\(r.focused?.window.map { "\($0)" } ?? "none")"
}

private func steps(_ from: CGPoint, _ to: CGPoint) -> (first: Double, maxRest: Double, endsOnTarget: Bool) {
    let s = dragSteps(from: from, to: to, firstStep: 6, maxStep: 8)
    let distance = { (a: CGPoint, b: CGPoint) in Double(hypot(b.x - a.x, b.y - a.y)) }
    let first = s.first.map { distance(from, $0) } ?? 0
    var maxRest = 0.0
    for i in s.indices.dropFirst() { maxRest = max(maxRest, distance(s[i - 1], s[i])) }
    return ((first * 1000).rounded() / 1000, maxRest, s.last == to)
}

func runSelfTest() -> [String: Any] {
    var t = Table()

    for (text, want) in [
        ("ctrl+alt+cmd+2", "19 ctrl+alt+cmd"), ("ctrl+alt+cmd+shift+3", "20 ctrl+alt+cmd+shift"),
        ("ctrl+alt+cmd+f2", "120 ctrl+alt+cmd"), ("ctrl+alt+cmd+right", "124 ctrl+alt+cmd"),
        ("ctrl+alt+cmd+0", "29 ctrl+alt+cmd"), ("cmd+grave", "50 cmd"), ("shift+cmd+opt+ctrl+1", "18 ctrl+alt+cmd+shift"),
        ("ctrl+alt+cmd+l", "37 ctrl+alt+cmd"), ("cmd+n", "45 cmd"), ("ctrl+alt+cmd+left", "123 ctrl+alt+cmd"),
        ("esc", "53 "), ("return", "36 "), ("tab", "48 "), ("space", "49 "),
    ] {
        t.expect("\(combos): \(text)", want, combo(text))
    }
    for (digit, code) in [("1", 18), ("2", 19), ("3", 20), ("4", 21), ("5", 23), ("6", 22), ("7", 26), ("8", 28), ("9", 25), ("0", 29)] {
        t.expect("\(combos): digit \(digit)", "\(code) ctrl+alt+cmd", combo("ctrl+alt+cmd+\(digit)"))
    }
    for (n, code) in [122, 120, 99, 118, 96, 97, 98, 100, 101].enumerated() {
        t.expect("\(combos): f\(n + 1)", "\(code) ctrl+alt+cmd", combo("ctrl+alt+cmd+f\(n + 1)"))
    }
    let fnKeys = (1...9).map { "ctrl+alt+cmd+f\($0)" }
    for text in fnKeys + ["ctrl+alt+cmd+2", "ctrl+alt+cmd+0", "ctrl+alt+cmd+f", "ctrl+alt+cmd+c", "cmd+n", "ctrl+alt+cmd+right"] {
        let c = try? parseCombo(text)
        let fn = fnKeys.contains(text)
        let want = c.map { $0.flags.union(fn ? .maskSecondaryFn : []) }
        t.expect("\(fnFlag): \(text)", [want, want], c.map { keyEvents($0).map { $0?.flags } } ?? [])
    }

    for text in ["ctrl+alt+cmd+f10", "ctrl+ctrl+1", "cmd+", "hyper+1", "", "ctrl+alt+cmd", "Ctrl+1", "ctrl+alt+cmd+1+2"] {
        t.expectUsage("\(badCombos): \(text)") { try parseCombo(text) }
    }

    t.expect("\(globals): ctrl+alt+cmd+shift+4", .allow, verdict("ctrl+alt+cmd+shift+4", .global, focused: nil))
    t.expect("\(globals): alt+cmd+2", .refuse("not_global"), verdict("alt+cmd+2", .global, focused: nil))
    t.expect("\(globals): cmd+n", .refuse("not_global"), verdict("cmd+n", .global, focused: nil))

    let plain = FocusedElement(pid: 500, bundle: "com.google.Chrome", role: "AXWebArea", subrole: nil, window: 42, windowTitle: "x")
    for text in ["return", "esc", "cmd+return", "ctrl+alt+cmd+esc"] {
        t.expect("\(returnEsc): \(text) global", .refuse("hid_return_esc"), verdict(text, .global, focused: plain))
        t.expect("\(returnEsc): \(text) window", .refuse("hid_return_esc"), verdict(text, .window(42), focused: plain))
        t.expect("\(returnEsc): \(text) pid", .refuse("hid_return_esc"), verdict(text, .pid(500, window: nil), focused: plain))
    }
    t.expect("\(returnEsc): prompt-key return", "36", (try? promptKeyCode("return")).map { "\($0)" } ?? "usage")
    t.expect("\(returnEsc): prompt-key esc", "53", (try? promptKeyCode("esc")).map { "\($0)" } ?? "usage")
    for key in ["tab", "1", "cmd+return", ""] {
        t.expectUsage("\(returnEsc): prompt-key \(key)") { try promptKeyCode(key) }
    }

    for bundle in ["dev.herdr.app", "dev.herdr.core", "com.t3tools.t3code"] {
        let guarded = FocusedElement(pid: 77, bundle: bundle, role: "AXTextArea", subrole: nil, window: 42, windowTitle: "w")
        t.expect("\(focusRule): \(bundle) window key", .refuse("protected_focus"), verdict("cmd+n", .window(42), focused: guarded))
        t.expect("\(focusRule): \(bundle) pid key", .refuse("protected_focus"), verdict("cmd+n", .pid(500, window: nil), focused: guarded))
        t.expect("\(focusRule): \(bundle) global key", .allow, verdict("ctrl+alt+cmd+2", .global, focused: guarded))
    }
    t.expect("\(focusRule): unreadable window key", .refuse("focus_unreadable"), verdict("cmd+n", .window(42), focused: nil))
    t.expect("\(focusRule): unreadable pid key", .refuse("focus_unreadable"), verdict("cmd+n", .pid(500, window: nil), focused: nil))
    t.expect("\(focusRule): unreadable global key", .allow, verdict("ctrl+alt+cmd+2", .global, focused: nil))
    t.expect("\(focusRule): another window", .refuse("focus_mismatch"), verdict("cmd+n", .window(43), focused: plain))
    t.expect("\(focusRule): the expected window", .allow, verdict("cmd+n", .window(42), focused: plain))

    let field = FocusedElement(pid: 900, bundle: "dev.diegorv.koko-spaces", role: "AXTextField", subrole: nil, window: 7, windowTitle: "Name")
    t.expect("\(promptRule): the prompt", true, isPrompt(field, kokoPid: 900, title: "Name"))
    t.expect("\(promptRule): another pid", false, isPrompt(field, kokoPid: 901, title: "Name"))
    t.expect("\(promptRule): another title", false, isPrompt(field, kokoPid: 900, title: "Name "))
    t.expect("\(promptRule): a text area", false, isPrompt(FocusedElement(pid: 900, bundle: nil, role: "AXTextArea", subrole: nil, window: 7, windowTitle: "Name"), kokoPid: 900, title: "Name"))
    t.expect("\(promptRule): no window title", false, isPrompt(FocusedElement(pid: 900, bundle: nil, role: "AXTextField", subrole: nil, window: nil, windowTitle: nil), kokoPid: 900, title: "Name"))
    t.expect("\(promptRule): unreadable", false, isPrompt(nil, kokoPid: 900, title: "Name"))
    // koko's prompt is a non-activating panel: the system-wide read names the front app (live run 1, Issue 23).
    let front = FocusedElement(pid: 500, bundle: "dev.diegorv.koko-e2e.window", role: "AXWindow", subrole: "AXStandardWindow", window: 42, windowTitle: "sink")
    t.expect("\(promptRule): koko's own focus first", field, promptFocus([field, front], kokoPid: 900, title: "Name"))
    t.expect("\(promptRule): the system-wide read when koko's is not the prompt", field, promptFocus([nil, field], kokoPid: 900, title: "Name"))
    t.expect("\(promptRule): neither is the prompt", nil, promptFocus([nil, front], kokoPid: 900, title: "Name"))

    // A window with no focusable view (KokoE2EWindow) has no focused element: its window stands in.
    t.expect("\(focusRule): an element wins over its window", plain, effectiveFocus(element: plain, frontWindow: front))
    t.expect("\(focusRule): no element, the front window", front, effectiveFocus(element: nil, frontWindow: front))
    t.expect("\(focusRule): the sink's window takes a window key", .allow, verdict("a", .window(42), focused: effectiveFocus(element: nil, frontWindow: front)))
    let herdrWindow = FocusedElement(pid: 77, bundle: "dev.herdr.app", role: "AXWindow", subrole: "AXStandardWindow", window: 42, windowTitle: "Herdr")
    t.expect("\(focusRule): Herdr's window with no element still refuses", .refuse("protected_focus"), verdict("a", .window(42), focused: effectiveFocus(element: nil, frontWindow: herdrWindow)))
    t.expect("\(focusRule): nothing at all stays unreadable", .refuse("focus_unreadable"), verdict("a", .window(42), focused: effectiveFocus(element: nil, frontWindow: nil)))

    // Live run 2, run 5 (Issue 09): VS Code's window was in front, yet AX named no focus until Chromium's tree is on.
    t.expect("\(manualRule): unreadable, the target's app", 600, manualAccessibilityPid(targetPid: 600, bundle: "com.microsoft.VSCode", focused: nil))
    t.expect("\(manualRule): a readable focus writes nothing", nil, manualAccessibilityPid(targetPid: 600, bundle: "com.microsoft.VSCode", focused: plain))
    t.expect("\(manualRule): a global key has no target app", nil, manualAccessibilityPid(targetPid: nil, bundle: nil, focused: nil))
    for bundle in ["dev.herdr.app", "dev.herdr.core", "com.t3tools.t3code"] {
        t.expect("\(manualRule): never \(bundle)", nil, manualAccessibilityPid(targetPid: 77, bundle: bundle, focused: nil))
    }

    let code = { (id: CGWindowID, pid: pid_t, layer: Int, alpha: Double) in
        CGWin(id: id, pid: pid, layer: layer, onscreen: true, alpha: alpha, frame: CGRect(x: -242, y: -1050, width: 1920, height: 1050))
    }
    let vscode = code(42, 600, 0, 1)
    let kokoBorder = code(3, 900, 3, 1)
    let standIn = cgFocus(expected: 42, frontPid: 600, frontBundle: "com.microsoft.VSCode", windows: [kokoBorder, vscode, code(43, 600, 0, 1)])
    t.expect("\(cgFocusRule): the front app's front window", FocusedElement(pid: 600, bundle: "com.microsoft.VSCode", role: nil, subrole: nil, window: 42, windowTitle: nil), standIn)
    t.expect("\(cgFocusRule): it takes a window key", .allow, verdict("ctrl+alt+cmd+f2", .window(42), focused: standIn))
    t.expect("\(cgFocusRule): it takes a pid key with that window", .allow, verdict("cmd+n", .pid(600, window: 42), focused: standIn, pidBundle: "com.microsoft.VSCode"))
    t.expect("\(cgFocusRule): another window of the front app in front", nil, cgFocus(expected: 42, frontPid: 600, frontBundle: "com.microsoft.VSCode", windows: [code(43, 600, 0, 1), vscode]))
    t.expect("\(cgFocusRule): another app's window in front still leaves the front app's", 42, cgFocus(expected: 42, frontPid: 600, frontBundle: "com.microsoft.VSCode", windows: [code(9, 500, 0, 1), vscode])?.window)
    t.expect("\(cgFocusRule): the expected window of an app not in front", nil, cgFocus(expected: 42, frontPid: 500, frontBundle: "com.google.Chrome", windows: [vscode, code(9, 500, 0, 1)]))
    t.expect("\(cgFocusRule): a transparent window is skipped", 42, cgFocus(expected: 42, frontPid: 600, frontBundle: nil, windows: [code(43, 600, 0, 0), vscode])?.window)
    t.expect("\(cgFocusRule): an off-screen window is skipped", 42, cgFocus(expected: 42, frontPid: 600, frontBundle: nil, windows: [CGWin(id: 43, pid: 600, layer: 0, onscreen: false, alpha: 1, frame: .zero), vscode])?.window)
    t.expect("\(cgFocusRule): no expected window", nil, cgFocus(expected: nil, frontPid: 600, frontBundle: nil, windows: [vscode]))
    t.expect("\(cgFocusRule): no front app", nil, cgFocus(expected: 42, frontPid: nil, frontBundle: nil, windows: [vscode]))
    let herdrFront = cgFocus(expected: 42, frontPid: 77, frontBundle: "dev.herdr.app", windows: [code(42, 77, 0, 1)])
    t.expect("\(cgFocusRule): Herdr standing in still refuses", .refuse("protected_focus"), verdict("a", .window(42), focused: herdrFront))
    t.expect("\(cgFocusRule): not front by any read stays unreadable", .refuse("focus_unreadable"), verdict("a", .window(43), focused: cgFocus(expected: 43, frontPid: 600, frontBundle: nil, windows: [vscode, code(43, 600, 0, 1)])))

    let vscodeAX = FocusedElement(pid: 600, bundle: "com.microsoft.VSCode", role: "AXTextArea", subrole: nil, window: 42, windowTitle: "x")
    t.expect("\(postFocusRule): a readable focus reads AX once", "ax -> ax set=false window=42", focusRun("ctrl+alt+cmd+f2", .window(42), ax: [vscodeAX]))
    t.expect("\(postFocusRule): the write, then AX names the focus", "ax,write 600,ax -> ax set=true window=42", focusRun("ctrl+alt+cmd+f2", .window(42), ax: [nil, vscodeAX]))
    t.expect("\(postFocusRule): AX still blank, the CG stand-in", "ax,write 600,ax,cg 42 -> cg set=true window=42", focusRun("ctrl+alt+cmd+f2", .window(42), ax: [nil, nil], cg: standIn))
    t.expect("\(postFocusRule): not front by any read", "ax,write 600,ax,cg 42 -> none set=true window=none", focusRun("ctrl+alt+cmd+f2", .window(42), ax: [nil, nil]))
    t.expect("\(postFocusRule): a pid post with its window", "ax,write 600,ax,cg 42 -> cg set=true window=42", focusRun("cmd+n", .pid(600, window: 42), pidBundle: "com.microsoft.VSCode", ax: [nil, nil], cg: standIn))
    t.expect("\(postFocusRule): a pid post with no window has no stand-in", "ax,write 600,ax -> none set=true window=none", focusRun("cmd+n", .pid(600, window: nil), pidBundle: "com.microsoft.VSCode", ax: [nil, nil]))
    t.expect("\(postFocusRule): return is refused anyway, so no write", "ax,cg 42 -> cg set=false window=42", focusRun("return", .window(42), ax: [nil], cg: standIn))
    t.expect("\(postFocusRule): a pid-posted ctrl+alt+cmd combo is a usage error anyway, so no write", "ax -> none set=false window=none", focusRun("ctrl+alt+cmd+x", .pid(600, window: nil), pidBundle: "com.microsoft.VSCode", ax: [nil]))
    t.expect("\(postFocusRule): a protected pid is refused anyway, so no write", "ax -> none set=false window=none", focusRun("cmd+n", .pid(77, window: nil), pidBundle: "com.t3tools.t3code", targetPid: 77, targetBundle: "com.t3tools.t3code", ax: [nil]))
    t.expect("\(postFocusRule): a global key writes nothing and has no stand-in", "ax -> none set=false window=none", focusRun("ctrl+alt+cmd+f2", .global, targetPid: nil, targetBundle: nil, ax: [nil]))
    t.expect("\(postFocusRule): a window of T3 Code is never written to", "ax,cg 42 -> none set=false window=none", focusRun("a", .window(42), targetPid: 77, targetBundle: "com.t3tools.t3code", ax: [nil]))

    t.expect("\(pidRule): protected pid", .refuse("protected_pid"), verdict("cmd+n", .pid(77, window: nil), focused: plain, pidBundle: "dev.herdr.app"))
    t.expect("\(pidRule): T3 Code pid", .refuse("protected_pid"), verdict("cmd+h", .pid(77, window: nil), focused: plain, pidBundle: "com.t3tools.t3code"))
    let hotkeyByPid = verdict("ctrl+alt+cmd+n", .pid(500, window: nil), focused: plain, pidBundle: "com.google.Chrome")
    t.expect("\(pidRule): ctrl+alt+cmd", "usage", { if case .usage = hotkeyByPid { return "usage" } else { return "\(hotkeyByPid)" } }())
    t.expect("\(pidRule): cmd+n to Chrome", .allow, verdict("cmd+n", .pid(500, window: nil), focused: plain, pidBundle: "com.google.Chrome"))
    t.expect("\(pidRule): cmd+n to Chrome, expected window", .refuse("focus_mismatch"), verdict("cmd+n", .pid(500, window: 43), focused: plain, pidBundle: "com.google.Chrome"))

    let frame = CGRect(x: 100, y: 200, width: 1000, height: 600)
    let withClose = titlebarCandidates(frame: frame, closeMidY: 214)
    t.expect("\(grabRule): count with a close button", 20, withClose.count)
    t.expect("\(grabRule): first five on the close button's line", [600.0, 450, 750, 300, 900].map { CGPoint(x: $0, y: 214) }, Array(withClose.prefix(5)))
    t.expect("\(grabRule): then +6", CGPoint(x: 600, y: 206), withClose[5])
    let noClose = titlebarCandidates(frame: frame, closeMidY: nil)
    t.expect("\(grabRule): count without a close button", 15, noClose.count)
    t.expect("\(grabRule): last is 80 % at +20", CGPoint(x: 900, y: 220), noClose.last)
    let display = CGRect(x: 0, y: 0, width: 1470, height: 956)
    t.expect("\(grabRule): left edge, 2 pt inside", CGPoint(x: 102, y: 500), edgeCandidate(frame: frame, edge: .left, displays: [display]))
    t.expect("\(grabRule): right edge clipped to the display", CGPoint(x: 1098, y: 578), edgeCandidate(frame: CGRect(x: 100, y: 200, width: 1000, height: 900), edge: .right, displays: [display]))
    t.expect("\(grabRule): bottom edge", CGPoint(x: 600, y: 798), edgeCandidate(frame: frame, edge: .bottom, displays: [display]))
    t.expect("\(grabRule): top edge off every display", nil, edgeCandidate(frame: CGRect(x: 3000, y: 0, width: 100, height: 100), edge: .top, displays: [display]))
    let ok = HitInfo(role: "AXWindow", subrole: "AXStandardWindow", hasPress: false, ancestors: [], elementWindow: 42, topWindow: 42)
    t.expect("\(grabRule): the window itself", nil, grabVerdict(target: 42, hit: ok))
    for role in ["AXToolbar", "AXGroup", "AXStaticText"] {
        t.expect("\(grabRule): \(role)", nil, grabVerdict(target: 42, hit: ok.changed { $0.role = role }))
    }
    for role in ["AXButton", "AXRadioButton", "AXTab", "AXTabGroup", "AXPopUpButton", "AXMenuButton", "AXTextField", "AXTextArea", "AXCheckBox", "AXLink", "AXComboBox", "AXSlider"] {
        t.expect("\(grabRule): \(role)", "control \(role)", grabVerdict(target: 42, hit: ok.changed { $0.role = role }))
    }
    t.expect("\(grabRule): AXWebArea is not a title bar", "role AXWebArea", grabVerdict(target: 42, hit: ok.changed { $0.role = "AXWebArea" }))
    t.expect("\(grabRule): offers AXPress", "offers AXPress", grabVerdict(target: 42, hit: ok.changed { $0.role = "AXGroup"; $0.hasPress = true }))
    t.expect("\(grabRule): inside a tab", "inside AXTab", grabVerdict(target: 42, hit: ok.changed { $0.role = "AXGroup"; $0.ancestors = [Ancestor(role: "AXGroup", hasPress: false), Ancestor(role: "AXTab", hasPress: false)] }))
    t.expect("\(grabRule): inside a pressable group", "inside an element with AXPress", grabVerdict(target: 42, hit: ok.changed { $0.role = "AXStaticText"; $0.ancestors = [Ancestor(role: "AXGroup", hasPress: true)] }))
    t.expect("\(grabRule): another window on top", "window 9 on top", grabVerdict(target: 42, hit: ok.changed { $0.topWindow = 9 }))
    t.expect("\(grabRule): no window at the point", "no window on top", grabVerdict(target: 42, hit: ok.changed { $0.topWindow = nil }))
    t.expect("\(grabRule): another window's element", "element of window 9", grabVerdict(target: 42, hit: ok.changed { $0.elementWindow = 9 }))
    t.expect("\(grabRule): the first safe one wins", 1, firstSafe(["control AXButton", nil, nil]))
    t.expect("\(grabRule): no safe candidate gives no point", nil, firstSafe(["control AXButton", "inside AXTab", "window 9 on top"]))

    let straight = steps(CGPoint(x: 0, y: 0), CGPoint(x: 50, y: 0))
    t.expect("\(dragRule): first step", 6.0, straight.first)
    t.expect("\(dragRule): later steps at most 8", true, straight.maxRest <= 8.000_001)
    t.expect("\(dragRule): ends on the target", true, straight.endsOnTarget)
    let diagonal = steps(CGPoint(x: 400, y: 300), CGPoint(x: 117.5, y: 911.25))
    t.expect("\(dragRule): diagonal first step", 6.0, diagonal.first)
    t.expect("\(dragRule): diagonal later steps at most 8", true, diagonal.maxRest <= 8.000_001)
    t.expect("\(dragRule): diagonal ends on the target", true, diagonal.endsOnTarget)
    t.expect("\(dragRule): a 50 pt drag is 7 steps", 7, dragSteps(from: .zero, to: CGPoint(x: 50, y: 0), firstStep: 6, maxStep: 8).count)
    t.expect("\(dragRule): a drag shorter than the first step is one step", [CGPoint(x: 4, y: 0)], dragSteps(from: .zero, to: CGPoint(x: 4, y: 0), firstStep: 6, maxStep: 8))

    t.expect("\(paceRule): step 0 ends one step-ms in", 1016.0, stepEndMs(pacedFromMs: 1000, step: 0, stepMs: 16))
    t.expect("\(paceRule): step 125 ends 126 step-ms in", 3016.0, stepEndMs(pacedFromMs: 1000, step: 125, stepMs: 16))
    t.expect("\(paceRule): reads start their cost early", 6.0, msUntil(1016 - 10, nowMs: 1000))
    t.expect("\(paceRule): reads that cost more than a step start at once", 0.0, msUntil(1016 - 20, nowMs: 1000))
    t.expect("\(paceRule): a step that overran sleeps nothing", 0.0, msUntil(1016, nowMs: 1030))

    let origin = CGPoint(x: 100, y: 100)
    let delta = CGVector(dx: 20, dy: -6)
    let noSlack = CGVector.zero
    let step = CGVector(dx: 7, dy: -2)
    t.expect("\(followRule): moved by the delta", true, windowFollows(startOrigin: origin, origin: CGPoint(x: 120, y: 94), cursorDelta: delta, lastStep: noSlack))
    t.expect("\(followRule): within 2 pt", true, windowFollows(startOrigin: origin, origin: CGPoint(x: 122, y: 92), cursorDelta: delta, lastStep: noSlack))
    t.expect("\(followRule): did not move", false, windowFollows(startOrigin: origin, origin: origin, cursorDelta: delta, lastStep: step))
    t.expect("\(followRule): 3 pt off with a zero step", false, windowFollows(startOrigin: origin, origin: CGPoint(x: 123, y: 94), cursorDelta: delta, lastStep: noSlack))
    t.expect("\(followRule): one step behind", true, windowFollows(startOrigin: origin, origin: CGPoint(x: 113, y: 96), cursorDelta: delta, lastStep: step))
    t.expect("\(followRule): one step ahead", true, windowFollows(startOrigin: origin, origin: CGPoint(x: 127, y: 92), cursorDelta: delta, lastStep: step))
    t.expect("\(followRule): two steps behind", false, windowFollows(startOrigin: origin, origin: CGPoint(x: 106, y: 98), cursorDelta: delta, lastStep: step))
    // Live run 1 (2026-11-24): Chrome in P07, GitHub Desktop in the Release gate, KokoE2EWindow in X1, each at step 3.
    t.expect("\(followRule): Chrome trailing on y", true, windowFollows(startOrigin: CGPoint(x: 22, y: 87), origin: CGPoint(x: 4, y: 95), cursorDelta: CGVector(dx: -17.2, dy: 11.5), lastStep: CGVector(dx: -6.1, dy: 4.1)))
    t.expect("\(followRule): GitHub Desktop trailing", true, windowFollows(startOrigin: CGPoint(x: 786, y: -996), origin: CGPoint(x: 773, y: -988), cursorDelta: CGVector(dx: -18.8, dy: 11.3), lastStep: CGVector(dx: -6.8, dy: 4.1)))
    t.expect("\(followRule): KokoE2EWindow leading", true, windowFollows(startOrigin: CGPoint(x: 718, y: -996), origin: CGPoint(x: 690, y: -995), cursorDelta: CGVector(dx: -21.9, dy: 0.1), lastStep: CGVector(dx: -8.0, dy: 0)))
    t.expect("\(followRule): resized by 3", true, edgeResized(startSize: CGSize(width: 800, height: 600), size: CGSize(width: 803, height: 600)))
    t.expect("\(followRule): taller by 3", true, edgeResized(startSize: CGSize(width: 800, height: 600), size: CGSize(width: 800, height: 597)))
    t.expect("\(followRule): resized by 2", false, edgeResized(startSize: CGSize(width: 800, height: 600), size: CGSize(width: 802, height: 598)))

    // Probe run 1d (2026-11-25), P14 at --step-ms 8: checked at step 3, about 15 ms after the cursor started to
    // move, window 1 had not resized yet; the default pacing's drags (checked at 48 ms) resized.
    t.expect("\(edgeCheckRule): default pacing, step 3", 2, edgeCheckStep(followAfter: 3, stepMs: 16, stepCount: 24))
    t.expect("\(edgeCheckRule): step-ms 8, step 6", 5, edgeCheckStep(followAfter: 3, stepMs: 8, stepCount: 24))
    t.expect("\(edgeCheckRule): step-ms 32, still step 3", 2, edgeCheckStep(followAfter: 3, stepMs: 32, stepCount: 24))
    t.expect("\(edgeCheckRule): follow-after 5 at step-ms 8 waits 80 ms", 9, edgeCheckStep(followAfter: 5, stepMs: 8, stepCount: 24))
    t.expect("\(edgeCheckRule): a drag too short for 48 ms checks its last step", 3, edgeCheckStep(followAfter: 3, stepMs: 8, stepCount: 4))
    t.expect("\(edgeCheckRule): step-ms 0 checks the last step", 23, edgeCheckStep(followAfter: 3, stepMs: 0, stepCount: 24))

    // zones-01 runs 20261202-102301 and 104752: Chrome-A, 1323 pt wide, followed the last drag step 22 pt late, after
    // kh's check. `reads` are ms after the check, one every 16 ms; the window reads `size` from `from` ms on.
    let startSize = CGSize(width: 1323, height: 878)
    let lateSize = CGSize(width: 1301, height: 878)
    let reads = { (until: Double, from: Double, size: CGSize?) in
        stride(from: 16.0, through: until, by: 16).map { (ms: $0, size: $0 >= from ? size : startSize) }
    }
    let wait = { (r: [(ms: Double, size: CGSize?)]) in lateResize(reads: r, startSize: startSize, waitMs: lateResizeWaitMs) }
    t.expect("\(lateResizeRule): no read yet waits", LateResize.wait, wait([]))
    t.expect("\(lateResizeRule): a window that never moved waits at 288 ms", LateResize.wait, wait(reads(288, .infinity, nil)))
    t.expect("\(lateResizeRule): a window that never moved gives up at 304 ms", LateResize.gaveUp, wait(reads(304, .infinity, nil)))
    t.expect("\(lateResizeRule): 102301, read late at 16 ms, goes on", LateResize.followed, wait(reads(16, 16, lateSize)))
    t.expect("\(lateResizeRule): 104752, late at 112 ms, waits at 96 ms", LateResize.wait, wait(reads(96, 112, lateSize)))
    t.expect("\(lateResizeRule): 104752, late at 112 ms, goes on at 112 ms", LateResize.followed, wait(reads(112, 112, lateSize)))
    t.expect("\(lateResizeRule): a resize read at 304 ms goes on", LateResize.followed, wait(reads(304, 304, lateSize)))
    t.expect("\(lateResizeRule): a resize of 2 pt is no resize", LateResize.gaveUp, wait(reads(304, 16, CGSize(width: 1321, height: 878))))
    t.expect("\(lateResizeRule): a resize of 3 pt is a resize", LateResize.followed, wait(reads(16, 16, CGSize(width: 1320, height: 878))))
    t.expect("\(lateResizeRule): a window gone gives up at 304 ms", LateResize.gaveUp, wait(reads(304, 16, nil)))

    // Probe run 1c (2026-11-25), P14: window 1 ends at x 718, window 2 sits flush from there and was zoned last,
    // koko's border (layer 3) outlines window 2, and the press is 2 pt inside window 1's right edge.
    let win = { (id: CGWindowID, layer: Int, frame: CGRect) in CGWin(id: id, pid: 9, layer: layer, onscreen: true, alpha: 1, frame: frame) }
    let w1 = win(1, 0, CGRect(x: -242, y: -996, width: 960, height: 929))
    let w2 = win(2, 0, CGRect(x: 718, y: -996, width: 960, height: 929))
    let border = win(3, 3, CGRect(x: 716, y: -997, width: 963, height: 933))
    let press = CGPoint(x: 716, y: -531.5)
    t.expect("\(neighbourRule): the flush window is a neighbour", [2], edgeNeighbours(of: 1, at: press, in: [border, w2, w1]).map(\.id))
    t.expect("\(neighbourRule): the flush window in front", 2, neighbourInFront(of: 1, at: press, in: [border, w2, w1])?.id)
    t.expect("\(neighbourRule): the target in front", nil, neighbourInFront(of: 1, at: press, in: [border, w1, w2])?.id)
    let w2Away = win(2, 0, CGRect(x: 723, y: -996, width: 955, height: 929))
    t.expect("\(neighbourRule): 7 pt away is no neighbour", nil, neighbourInFront(of: 1, at: press, in: [w2Away, w1])?.id)
    t.expect("\(neighbourRule): 6 pt away is one", 2, neighbourInFront(of: 1, at: press, in: [win(2, 0, CGRect(x: 722, y: -996, width: 956, height: 929)), w1])?.id)
    t.expect("\(neighbourRule): a target missing from the list has every neighbour in front", 2, neighbourInFront(of: 1, at: press, in: [border, w2])?.id)
    let hidden = CGWin(id: 2, pid: 9, layer: 0, onscreen: true, alpha: 0, frame: w2.frame)
    t.expect("\(neighbourRule): a transparent window is no neighbour", nil, neighbourInFront(of: 1, at: press, in: [hidden, w1])?.id)

    t.expect("\(ownerRule): touched", true, ownerInputSeen(hidIdleS: 0.1, sinceOwnPostS: 1.0))
    t.expect("\(ownerRule): only 0.2 s shorter", false, ownerInputSeen(hidIdleS: 0.8, sinceOwnPostS: 1.0))
    t.expect("\(ownerRule): our own post reset it", false, ownerInputSeen(hidIdleS: 1.0, sinceOwnPostS: 1.0))
    t.expect("\(ownerRule): longer idle", false, ownerInputSeen(hidIdleS: 30, sinceOwnPostS: 1.0))

    t.expect("\(phaseRule): none", "ok", t.outcome { try parseShift("none") })
    t.expect("\(phaseRule): hold", "ok", t.outcome { try parseShift("hold") })
    let threePhases = "phases:down@0,up@0.4,down@0.75"
    t.expect("\(phaseRule): parses", [ShiftPhase(down: true, at: 0), ShiftPhase(down: false, at: 0.4), ShiftPhase(down: true, at: 0.75)], (try? parseShift(threePhases))?.phases)
    t.expect("\(phaseRule): long enough", "ok", t.outcome { try validatePhases([ShiftPhase(down: true, at: 0), ShiftPhase(down: false, at: 0.4), ShiftPhase(down: true, at: 0.75)], draggedMs: 1000, dwellMs: 250) })
    t.expectUsage("\(phaseRule): 50 ms phase") { try validatePhases([ShiftPhase(down: true, at: 0), ShiftPhase(down: false, at: 0.05)], draggedMs: 1000, dwellMs: 250) }
    t.expectUsage("\(phaseRule): 100 ms first gap") { try validatePhases([ShiftPhase(down: true, at: 0.1)], draggedMs: 1000, dwellMs: 250) }
    t.expectUsage("\(phaseRule): 100 ms last phase") { try validatePhases([ShiftPhase(down: true, at: 0)], draggedMs: 100, dwellMs: 0) }
    for bad in ["phases:up@0", "phases:down@0.5,up@0.4", "phases:down@0,down@0.5", "phases:down@1", "phases:", "phases:down", "sometimes"] {
        t.expectUsage("\(phaseRule): \(bad)") { try parseShift(bad) }
    }
    let longDrag = ["--window", "42", "--from", "0,0", "--to", "400,0", "--shift", threePhases]
    t.expect("\(phaseRule): a drag with phases", "ok", t.outcome { try parseDrag(longDrag) })
    t.expectUsage("\(phaseRule): a drag too short for its phases") { try parseDrag(["--window", "42", "--from", "0,0", "--to", "40,0", "--shift", threePhases]) }

    t.expect("\(allowProtectedRule): mouse drag", true, (try? parseDrag(["--window", "42", "--from", "0,0", "--to", "50,0", "--allow-protected"]))?.allowProtected)
    t.expectUsage("\(allowProtectedRule): keys post") { try parseKeysPost(["ctrl+alt+cmd+1", "--global", "--allow-protected"]) }
    t.expectUsage("\(allowProtectedRule): keys post with a window") { try parseKeysPost(["cmd+n", "--expect-window", "42", "--allow-protected"]) }
    t.expectUsage("keys post needs a target") { try parseKeysPost(["cmd+n"]) }
    t.expectUsage("keys post takes one target kind") { try parseKeysPost(["ctrl+alt+cmd+1", "--global", "--expect-window", "42"]) }
    t.expectUsage("keys post takes no pid with --global") { try parseKeysPost(["ctrl+alt+cmd+1", "--global", "--pid", "500"]) }
    t.expectUsage("keys post takes flags or flags-changed") { try parseKeysPost(["ctrl+alt+cmd+1", "--global", "--mod-events", "both"]) }
    t.expect("keys post --pid with --expect-window", "ok", t.outcome { try parseKeysPost(["cmd+n", "--pid", "500", "--expect-window", "42"]) })

    for (group, sub) in subcommands {
        t.expect("\(usageRule): \(group) \(sub)", true, usageText.contains("kh \(group)\(sub.isEmpty ? "" : " \(sub)")"))
    }

    t.expect("\(displayRule): the main display", CGRect(x: 0, y: 0, width: 1470, height: 956), cgRect(fromAppKit: CGRect(x: 0, y: 0, width: 1470, height: 956), mainHeight: 956))
    t.expect("\(displayRule): a display above", CGRect(x: -242, y: -1080, width: 1920, height: 1080), cgRect(fromAppKit: CGRect(x: -242, y: 956, width: 1920, height: 1080), mainHeight: 956))

    for bundle in ["dev.herdr.app", "dev.herdr.core", "com.t3tools.t3code"] {
        t.expect("\(activateRule): \(bundle)", Verdict.refuse("protected_app"), activateVerdict(bundle: bundle))
    }
    for bundle in ["com.google.Chrome", "dev.diegorv.koko-e2e.window", nil] {
        t.expect("\(activateRule): \(bundle ?? "no bundle") is allowed", Verdict.allow, activateVerdict(bundle: bundle))
    }

    // The MacBook's Dock along its bottom edge, as `kh windows list` shows it (layer 20).
    let dockWindow = CGWin(id: 7, pid: 50, layer: 20, onscreen: true, alpha: 1, frame: CGRect(x: 300, y: 890, width: 870, height: 66))
    let onDock = CGPoint(x: 735, y: 923)
    let bundleOfPid: (pid_t) -> String? = { [50: "com.apple.dock", 51: "com.google.Chrome"][$0] }
    let chromeOver = CGWin(id: 8, pid: 51, layer: 0, onscreen: true, alpha: 1, frame: CGRect(x: 0, y: 87, width: 1470, height: 869))
    t.expect("\(dockRule): the Dock's own window", nil, dockClickRefusal(at: onDock, windows: [dockWindow], bundleOf: bundleOfPid))
    t.expect("\(dockRule): another window in front of it", "not_dock", dockClickRefusal(at: onDock, windows: [chromeOver, dockWindow], bundleOf: bundleOfPid))
    t.expect("\(dockRule): a window of another app only", "not_dock", dockClickRefusal(at: onDock, windows: [chromeOver], bundleOf: bundleOfPid))
    t.expect("\(dockRule): no window at the point", "not_dock", dockClickRefusal(at: CGPoint(x: 10, y: 10), windows: [dockWindow], bundleOf: bundleOfPid))
    let clear = CGWin(id: 9, pid: 51, layer: 25, onscreen: true, alpha: 0, frame: chromeOver.frame)
    t.expect("\(dockRule): a transparent window in front is skipped", nil, dockClickRefusal(at: onDock, windows: [clear, dockWindow], bundleOf: bundleOfPid))

    let github = DockItem(title: "GitHub Desktop", bundle: "com.github.GitHubClient")
    t.expect("\(dockItemRule): the expected item", nil, dockItemRefusal(expected: "GitHub Desktop", found: github))
    t.expect("\(dockItemRule): another item", "wrong_item", dockItemRefusal(expected: "GitHub Desktop", found: DockItem(title: "Claude", bundle: "com.anthropic.claudefordesktop")))
    t.expect("\(dockItemRule): no Dock item at the point", "no_dock_item", dockItemRefusal(expected: "GitHub Desktop", found: nil))
    for bundle in ["dev.herdr.app", "com.t3tools.t3code"] {
        t.expect("\(dockItemRule): \(bundle)'s item, even when expected", "protected_item", dockItemRefusal(expected: "GitHub Desktop", found: DockItem(title: "GitHub Desktop", bundle: bundle)))
    }

    t.expect("\(enclosingBundleRule): an app's main executable", "/Applications/koko spaces.app", enclosingBundle(ofExecutable: "/Applications/koko spaces.app/Contents/MacOS/koko spaces"))
    let chromeHelperApp =
        "/Applications/Google Chrome.app/Contents/Frameworks/Google Chrome Framework.framework/Versions/142.0.7444.60/Helpers/Google Chrome Helper (Renderer).app"
    t.expect(
        "\(enclosingBundleRule): a helper inside a nested .app", chromeHelperApp,
        enclosingBundle(ofExecutable: chromeHelperApp + "/Contents/MacOS/Google Chrome Helper (Renderer)"))
    let photosExtension = "/System/Applications/Photos.app/Contents/PlugIns/PhotosReliveWidget.appex"
    t.expect(
        "\(enclosingBundleRule): an app extension inside an .app", photosExtension,
        enclosingBundle(ofExecutable: photosExtension + "/Contents/MacOS/PhotosReliveWidget"))
    let dockHelper = "/System/Library/CoreServices/Dock.app/Contents/XPCServices/DockHelper.xpc"
    t.expect(
        "\(enclosingBundleRule): an XPC service inside an .app", dockHelper,
        enclosingBundle(ofExecutable: dockHelper + "/Contents/MacOS/DockHelper"))
    t.expect("\(enclosingBundleRule): a bare binary outside any .app", nil, enclosingBundle(ofExecutable: "/usr/libexec/universalaccessd"))

    return ["ok": t.failed.isEmpty, "cases": t.cases, "failed": t.failed]
}
