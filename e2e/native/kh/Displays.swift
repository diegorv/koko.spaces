import AppKit
import CoreGraphics
import Foundation

// `kh displays`: macOS's own frame and visible frame of each display in CG points (a port of
// scripts/smoke/probe.swift's screens). The visible frame has no koko `barTopInset` taken off: the
// independent geometry oracle starts from it.

/// AppKit's bottom-left frame as a CG frame, flipped with the main display's height (SW-41).
func cgRect(fromAppKit r: CGRect, mainHeight: CGFloat) -> CGRect {
    CGRect(x: r.minX, y: mainHeight - r.maxY, width: r.width, height: r.height)
}

func displaysCommand() -> [String: Any] {
    // Without an NSApplication, macOS leaves a non-main display's menu bar in its visible frame
    // (probe.swift:5-7: the AW2724HF above the MacBook read 1080 instead of 1050).
    _ = NSApplication.shared
    let screens = NSScreen.screens
    guard let main = screens.first else { return ["displays": []] }
    let mainHeight = main.frame.height
    let displays = screens.enumerated().map { i, s -> [String: Any] in
        let id = (s.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
        // The same UUID koko's `<uuid>#<index>` display keys start with.
        let uuid = id.flatMap { CGDisplayCreateUUIDFromDisplayID($0)?.takeRetainedValue() }.flatMap { CFUUIDCreateString(nil, $0) as String? }
        return [
            "cgId": orNull(id.map { Int($0) }), "uuid": orNull(uuid), "main": i == 0, "name": s.localizedName,
            "builtIn": id.map { CGDisplayIsBuiltin($0) != 0 } ?? false,
            "frame": rectJSON(cgRect(fromAppKit: s.frame, mainHeight: mainHeight)),
            "visible": rectJSON(cgRect(fromAppKit: s.visibleFrame, mainHeight: mainHeight)),
        ]
    }
    return ["displays": displays]
}
