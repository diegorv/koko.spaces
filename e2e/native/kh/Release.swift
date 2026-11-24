import CoreGraphics
import Foundation

// Every event kh posts goes through `post`, which runs the lock and owner checks first and records what kh
// holds down, so a refusal, an exit, SIGTERM or SIGINT can let go of it (D3 item 9, R3 S1-1). SIGKILL skips
// all of this, which is why kh.ts runs `kh release-all` after a call that did not exit 0.

/// Every event comes from the HID system state, as a real keyboard's and mouse's would.
let eventSource = CGEventSource(stateID: .hidSystemState)

/// Modifiers kh pressed at the HID tap and has not released, in press order.
private(set) var heldModifiers: [Modifier] = []
private(set) var mouseIsDown = false
/// When kh last posted in this call, for the owner check.
private(set) var lastPostAt: Date?
/// Kept alive for the life of the process.
private var signalSources: [DispatchSourceSignal] = []

enum PostRoute {
    /// The HID tap: reaches koko's Carbon hotkeys and event taps.
    case hid
    /// `CGEventPostToPid`: reaches that process only.
    case pid(pid_t)

    var name: String {
        switch self {
        case .hid: "hid"
        case .pid: "pid"
        }
    }
}

private func deliver(_ event: CGEvent, _ route: PostRoute) {
    switch route {
    case .hid: event.post(tap: .cghidEventTap)
    case .pid(let pid): event.postToPid(pid)
    }
    lastPostAt = Date()
}

/// Posts `event` after the lock and owner checks. A left mouse-down or mouse-up updates what kh holds.
func post(_ event: CGEvent?, _ route: PostRoute = .hid) throws {
    guard let event else { throw KhExit.failed("failed", detail: "could not create the event") }
    try assertMayPost()
    deliver(event, route)
    if case .hid = route {
        if event.type == .leftMouseDown { mouseIsDown = true }
        if event.type == .leftMouseUp { mouseIsDown = false }
    }
}

func keyEvent(_ code: CGKeyCode, down: Bool, flags: CGEventFlags) -> CGEvent? {
    let e = CGEvent(keyboardEventSource: eventSource, virtualKey: code, keyDown: down)
    e?.flags = flags
    return e
}

/// A flagsChanged event for `modifier`; `flags` is the modifier state after it.
func modifierEvent(_ modifier: Modifier, flags: CGEventFlags) -> CGEvent? {
    let e = CGEvent(keyboardEventSource: eventSource, virtualKey: modifier.keyCode, keyDown: flags.contains(modifier.flag))
    e?.type = .flagsChanged
    e?.flags = flags
    return e
}

func mouseEvent(_ type: CGEventType, at point: CGPoint, flags: CGEventFlags = []) -> CGEvent? {
    let e = CGEvent(mouseEventSource: eventSource, mouseType: type, mouseCursorPosition: point, mouseButton: .left)
    e?.flags = flags
    return e
}

/// Presses `modifier` as a real key event; `flags` is the state after it.
func pressModifier(_ modifier: Modifier, flags: CGEventFlags, _ route: PostRoute = .hid) throws {
    try post(modifierEvent(modifier, flags: flags), route)
    if case .hid = route { heldModifiers.append(modifier) }
}

func liftModifier(_ modifier: Modifier, flags: CGEventFlags, _ route: PostRoute = .hid) throws {
    try post(modifierEvent(modifier, flags: flags), route)
    heldModifiers.removeAll { $0 == modifier }
}

func cursorPosition() -> CGPoint {
    CGEvent(source: nil)?.location ?? .zero
}

/// Lets go of what kh still holds, unchecked: it only releases, so it never refuses.
func releaseHeld() {
    var flags = heldModifiers.reduce(into: CGEventFlags()) { $0.insert($1.flag) }
    for m in heldModifiers.reversed() {
        flags.remove(m.flag)
        if let e = modifierEvent(m, flags: flags) { deliver(e, .hid) }
    }
    heldModifiers = []
    if mouseIsDown, let up = mouseEvent(.leftMouseUp, at: cursorPosition()) { deliver(up, .hid) }
    mouseIsDown = false
}

/// `kh release-all`: key-up for ⌃⌥⌘⇧ and a left mouse-up at the cursor, whatever this process holds, for
/// cleanup after another kh died or timed out. It never refuses, not even when the screen is locked.
func releaseAll() -> [String] {
    var released: [String] = []
    for m in [Modifier.ctrl, .alt, .cmd, .shift] {
        if let e = modifierEvent(m, flags: []) {
            deliver(e, .hid)
            released.append(m.rawValue)
        }
    }
    if let up = mouseEvent(.leftMouseUp, at: cursorPosition()) {
        deliver(up, .hid)
        released.append("mouse")
    }
    heldModifiers = []
    mouseIsDown = false
    return released
}

/// SIGTERM and SIGINT release and exit (143 and 130); every other exit releases through `atexit`. The signal
/// handlers run on a dispatch queue, because kh's main thread spends its pauses in `usleep`.
func installReleaseHandlers() {
    atexit { releaseHeld() }
    for (sig, code) in [(SIGTERM, Int32(143)), (SIGINT, Int32(130))] {
        signal(sig, SIG_IGN)
        let source = DispatchSource.makeSignalSource(signal: sig, queue: .global())
        source.setEventHandler {
            releaseHeld()
            exit(code)
        }
        source.resume()
        signalSources.append(source)
    }
}
