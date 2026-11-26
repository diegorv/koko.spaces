import ApplicationServices
import CoreGraphics
import Foundation

// `kh keys`: koko's hotkeys and app shortcuts posted at the HID tap or to one pid, and text and keys for
// koko's own prompts, pid-posted so they reach only koko even if the focus moves (R3 S1-1).

enum ModifierEvents: String {
    /// The flags ride on keyDown and keyUp only.
    case flags
    /// flagsChanged key-down for each modifier before the key, and key-up after it, as well.
    case flagsChanged = "flags-changed"
}

struct KeysPost: Equatable {
    let combo: Combo
    let target: KeyTarget
    let modifierEvents: ModifierEvents
}

/// `keys post <combo> (--expect-window <cg> | --global | --pid <pid>) [--mod-events …]`; `--pid` may also
/// come with `--expect-window`. There is no `--allow-protected` here (R3 S1-1): Herdr is never typed into.
func parseKeysPost(_ argv: [String]) throws -> KeysPost {
    let a = try Args(argv, valued: ["expect-window", "pid", "mod-events"], bare: ["global"])
    let combo = try parseCombo(try a.exactly(1, "one combo")[0])
    guard let events = ModifierEvents(rawValue: a.values["mod-events"] ?? "flags") else {
        throw KhExit.usage("--mod-events takes flags or flags-changed")
    }
    let window = try a.values["expect-window"].map(parseWindowID)
    let pid = try a.values["pid"].map(parsePid)
    let target: KeyTarget
    switch (a.has("global"), window, pid) {
    case (true, nil, nil): target = .global
    case (true, _, _): throw KhExit.usage("--global takes neither --expect-window nor --pid")
    case (false, _, let pid?): target = .pid(pid, window: window)
    case (false, let window?, nil): target = .window(window)
    case (false, nil, nil): throw KhExit.usage("keys post needs --expect-window, --global or --pid")
    }
    return KeysPost(combo: combo, target: target, modifierEvents: events)
}

func keysCommand(_ argv: [String]) throws -> [String: Any] {
    guard let sub = argv.first else { throw KhExit.usage("kh keys needs a subcommand\n\(usageText)") }
    let rest = Array(argv.dropFirst())
    switch sub {
    case "post": return try keysPost(try parseKeysPost(rest))
    case "text": return try keysText(rest)
    case "set-value": return try keysSetValue(rest)
    case "prompt-key": return try keysPromptKey(rest)
    default: throw KhExit.usage("unknown subcommand keys \(sub)\n\(usageText)")
    }
}

/// The key-down and key-up that `keys post` posts for `combo`. Creating them posts nothing, so the selftest reads them.
func keyEvents(_ combo: Combo) -> [CGEvent?] {
    [true, false].map { keyEvent(combo.keyCode, down: $0, flags: combo.keyFlags) }
}

private func keysPost(_ o: KeysPost) throws -> [String: Any] {
    var route = PostRoute.hid
    var pidBundle: String?
    let targetPid: pid_t?
    switch o.target {
    case .global:
        targetPid = nil
    case .window(let id):
        targetPid = cgWindow(id)?.pid
    case .pid(let pid, _):
        route = .pid(pid)
        pidBundle = bundleOf(pid)
        targetPid = pid
    }
    // The re-check runs here, in the same process right before the post, so no other process gets a turn
    // between the check and the event (D1 §2b). The AXManualAccessibility write, as `windows grab --electron`
    // makes it, shows only as `manualAccessibilitySet` in this post's JSON.
    let read = postFocus(
        combo: o.combo, target: o.target, pidBundle: pidBundle, targetPid: targetPid, targetBundle: targetPid.flatMap(bundleOf),
        readAX: { readFocused()?.0 }, setManualAccessibility: { setAttr(appElement($0), "AXManualAccessibility", kCFBooleanTrue) },
        cgStandIn: readCGFocus)
    let focused = read.focused
    let reads: [String: Any] = ["manualAccessibilitySet": read.manualAccessibilitySet, "focusRead": orNull(read.read)]
    switch postVerdict(combo: o.combo, target: o.target, focused: focused, pidBundle: pidBundle) {
    case .allow: break
    case .usage(let detail): throw KhExit.usage(detail)
    case .refuse(let code):
        throw KhExit.refused(code, detail: ["combo": o.combo.text, "focused": orNull(focused?.json), "pidBundle": orNull(pidBundle)].merging(reads) { a, _ in a })
    }
    var flags = CGEventFlags()
    if o.modifierEvents == .flagsChanged {
        for m in o.combo.modifiers {
            flags.insert(m.flag)
            try pressModifier(m, flags: flags, route)
        }
    }
    let postedAt = epochMs()
    for e in keyEvents(o.combo) { try post(e, route) }
    if o.modifierEvents == .flagsChanged {
        for m in o.combo.modifiers.reversed() {
            flags.remove(m.flag)
            try liftModifier(m, flags: flags, route)
        }
    }
    return [
        "ok": true, "combo": o.combo.text, "keyCode": Int(o.combo.keyCode), "flags": o.combo.modifiers.map(\.rawValue),
        "via": route.name, "postedAt": postedAt, "focused": orNull(focused?.json),
    ].merging(reads) { a, _ in a }
}

private struct Prompt {
    let kokoPid: pid_t
    let title: String
}

private func parsePrompt(_ a: Args) throws -> Prompt {
    Prompt(kokoPid: try parsePid(try a.required("koko-pid")), title: try a.required("prompt-title"))
}

/// The focused element when it is koko's prompt; otherwise a `not_prompt` refusal, and nothing is posted.
private func checkPrompt(_ p: Prompt, typed: Int? = nil) throws -> (FocusedElement, AXUIElement) {
    let reads = [readFocused(inApp: p.kokoPid), readFocused()]
    guard let hit = promptFocus(reads.map { $0?.0 }, kokoPid: p.kokoPid, title: p.title), let focused = reads.first(where: { $0?.0 == hit }) ?? nil else {
        var detail: [String: Any] = ["focused": orNull(reads[1]?.0.json), "kokoFocused": orNull(reads[0]?.0.json), "promptTitle": p.title]
        if let typed { detail["typed"] = typed }
        throw KhExit.refused("not_prompt", detail: detail)
    }
    return focused
}

private func keysText(_ argv: [String]) throws -> [String: Any] {
    let a = try Args(argv, valued: ["koko-pid", "prompt-title"])
    let text = try a.exactly(1, "one text")[0]
    let prompt = try parsePrompt(a)
    var typed = 0
    var focused: FocusedElement?
    for ch in text {
        // Checked before each character: the first mismatch stops the typing.
        focused = try checkPrompt(prompt, typed: typed).0
        let units = Array(String(ch).utf16)
        for down in [true, false] {
            let e = CGEvent(keyboardEventSource: eventSource, virtualKey: 0, keyDown: down)
            e?.keyboardSetUnicodeString(stringLength: units.count, unicodeString: units)
            try post(e, .pid(prompt.kokoPid))
        }
        typed += 1
        usleep(5_000)
    }
    return ["ok": true, "typed": typed, "focused": orNull(focused?.json)]
}

private func keysSetValue(_ argv: [String]) throws -> [String: Any] {
    let a = try Args(argv, valued: ["koko-pid", "prompt-title"])
    let text = try a.exactly(1, "one text")[0]
    let prompt = try parsePrompt(a)
    try assertMayPost()
    let (_, field) = try checkPrompt(prompt)
    guard setAttr(field, kAXValueAttribute, text as CFString) else { throw KhExit.failed("failed", detail: "the prompt took no AX value") }
    var range = CFRange()
    if let v = attr(field, kAXSelectedTextRangeAttribute), CFGetTypeID(v) == AXValueGetTypeID() {
        _ = AXValueGetValue(v as! AXValue, .cfRange, &range)
    }
    return [
        "ok": true, "value": attr(field, kAXValueAttribute) as? String ?? "",
        "selected": ["location": range.location, "length": range.length],
    ]
}

private func keysPromptKey(_ argv: [String]) throws -> [String: Any] {
    let a = try Args(argv, valued: ["koko-pid", "prompt-title"])
    let key = try a.exactly(1, "return or esc")[0]
    let code = try promptKeyCode(key)
    let prompt = try parsePrompt(a)
    let (focused, _) = try checkPrompt(prompt)
    try post(keyEvent(code, down: true, flags: []), .pid(prompt.kokoPid))
    try post(keyEvent(code, down: false, flags: []), .pid(prompt.kokoPid))
    return ["ok": true, "key": key, "via": "pid", "focused": focused.json]
}
