// Ported to e2e/native/kh (real-e2e Issue 04); deleted with the smoke in real-e2e Issue 20.
import CoreGraphics
import Foundation
// Usage: pointer x y | pointer check. Moves the pointer to (x, y), in CG
// coordinates, and clicks there: on a display's bare desktop, that click makes
// it koko's focused display. With `check`, only checks the precondition.
//
// Precondition: "Click wallpaper to reveal desktop" is "Only in Stage Manager"
// (com.apple.WindowManager EnableStandardClickToShowDesktop reads 0). With
// "Always", a wallpaper click slides every window aside, and koko would see
// moved windows right before the hotkey under test. Exits 2 otherwise.
let value = CFPreferencesCopyAppValue(
    "EnableStandardClickToShowDesktop" as CFString, "com.apple.WindowManager" as CFString)
guard (value as? NSNumber)?.intValue == 0 else {
    FileHandle.standardError.write(
        Data(
            ("pointer: set System Settings > Desktop & Dock > Click wallpaper to reveal desktop to "
                + "\"Only in Stage Manager\" (com.apple.WindowManager EnableStandardClickToShowDesktop "
                + "is \(value.map { "\($0)" } ?? "unset"), not 0)\n").utf8))
    exit(2)
}
let arguments = Array(CommandLine.arguments.dropFirst())
if arguments == ["check"] { exit(0) }
guard arguments.count == 2, let x = Double(arguments[0]), let y = Double(arguments[1]) else {
    FileHandle.standardError.write(Data("usage: pointer x y | pointer check\n".utf8))
    exit(64)
}
let src = CGEventSource(stateID: .hidSystemState)
func post(_ type: CGEventType) {
    CGEvent(mouseEventSource: src, mouseType: type, mouseCursorPosition: CGPoint(x: x, y: y), mouseButton: .left)!
        .post(tap: .cghidEventTap)
}
post(.mouseMoved); usleep(150_000)
post(.leftMouseDown); usleep(80_000)
post(.leftMouseUp)
