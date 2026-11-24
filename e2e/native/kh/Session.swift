import ApplicationServices
import CoreGraphics
import Foundation

// `kh session` (read only) and the checks kh runs before every posted event (spec, Safety: the lock is
// checked before every event, not only at preflight; R3 S1-1, S2-6).

private let windowManagerDomain = "com.apple.WindowManager"
/// The drags' settings (owner decision 10) and Stage Manager. `GloballyEnabled` is from memory; Issue 07's
/// probe confirms it.
private let windowManagerKeys = [
    "EnableTilingByEdgeDrag", "EnableTopTilingByEdgeDrag", "EnableTilingOptionAccelerator", "GloballyEnabled",
    "EnableStandardClickToShowDesktop",
]

/// A `com.apple.WindowManager` value as a raw number, nil when the key is missing. What a missing key means
/// is Issue 02's preflight rule, not kh's.
func windowManagerValue(_ key: String) -> Int? {
    (CFPreferencesCopyAppValue(key as CFString, windowManagerDomain as CFString) as? NSNumber)?.intValue
}

private struct LockState {
    let locked: Bool
    let onConsole: Bool
}

/// The key names are from memory; Issue 07's probe confirms them. No session dictionary (a remote login)
/// reads as off console.
private func lockState() -> LockState {
    let session = CGSessionCopyCurrentDictionary() as? [String: Any] ?? [:]
    return LockState(
        locked: session["CGSSessionScreenIsLocked"] as? Bool ?? false, onConsole: session["kCGSSessionOnConsoleKey"] as? Bool ?? false)
}

func hidIdleSeconds() -> Double {
    // kCGAnyInputEventType is ~0, a macro Swift does not import.
    guard let any = CGEventType(rawValue: ~0) else { return 0 }
    return CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: any)
}

/// Throws a refusal when kh must not post now: the screen is locked or the session is off console, or the
/// owner touched the Mac since kh's last post in this call (then everything kh holds is released first).
func assertMayPost() throws {
    let lock = lockState()
    if lock.locked || !lock.onConsole {
        throw KhExit.refused("screen_locked", detail: ["locked": lock.locked, "onConsole": lock.onConsole])
    }
    guard let last = lastPostAt else { return }
    let idle = hidIdleSeconds()
    let since = Date().timeIntervalSince(last)
    if ownerInputSeen(hidIdleS: idle, sinceOwnPostS: since) {
        releaseHeld()
        throw KhExit.refused("owner_input", detail: ["hidIdleS": idle, "sinceOwnPostS": since])
    }
}

private func displayAsleep() -> [String: Any] {
    var count: UInt32 = 0
    guard CGGetOnlineDisplayList(0, nil, &count) == .success, count > 0 else { return [:] }
    var ids = [CGDirectDisplayID](repeating: 0, count: Int(count))
    guard CGGetOnlineDisplayList(count, &ids, &count) == .success else { return [:] }
    var out: [String: Any] = [:]
    for id in ids.prefix(Int(count)) { out[String(id)] = CGDisplayIsAsleep(id) != 0 }
    return out
}

func sessionCommand() -> [String: Any] {
    let lock = lockState()
    var wm: [String: Any] = [:]
    for key in windowManagerKeys { wm[key] = orNull(windowManagerValue(key)) }
    return [
        "locked": lock.locked, "onConsole": lock.onConsole, "displayAsleep": displayAsleep(), "hidIdleS": hidIdleSeconds(),
        "tcc": [
            "accessibility": AXIsProcessTrusted(), "postEvent": CGPreflightPostEventAccess(),
            "screenCapture": CGPreflightScreenCaptureAccess(),
        ],
        "wm": wm,
    ]
}
