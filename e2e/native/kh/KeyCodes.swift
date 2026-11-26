import Carbon.HIToolbox
import CoreGraphics

// The combo grammar: lower-case tokens joined by `+`, each modifier at most once, then exactly one key.
// koko registers its hotkeys by key position, so every key is a fixed virtual key code (US ANSI layout).

/// A modifier, in the order kh presses them.
enum Modifier: String, CaseIterable {
    case ctrl, alt, cmd, shift

    var flag: CGEventFlags {
        switch self {
        case .ctrl: .maskControl
        case .alt: .maskAlternate
        case .cmd: .maskCommand
        case .shift: .maskShift
        }
    }

    /// The left-hand key's code, for flagsChanged events.
    var keyCode: CGKeyCode {
        switch self {
        case .ctrl: 59
        case .alt: 58
        case .cmd: 55
        case .shift: 56
        }
    }
}

/// A parsed combo.
struct Combo: Equatable {
    let text: String
    let key: String
    let keyCode: CGKeyCode
    /// In `Modifier.allCases` order, whatever order the text gave.
    let modifiers: [Modifier]

    var flags: CGEventFlags {
        modifiers.reduce(into: CGEventFlags()) { $0.insert($1.flag) }
    }

    /// The flags of the key-down and key-up: F1–F9 add the secondary-fn flag, as a hardware F key's events carry
    /// it. Posted without it, ⌃⌥⌘F-n never reached koko (live run 2, run 6; Issue 36).
    var keyFlags: CGEventFlags {
        functionKeys.contains(key) ? flags.union(.maskSecondaryFn) : flags
    }

    /// koko's global hotkeys all carry ⌃⌥⌘.
    var isGlobal: Bool {
        modifiers.contains(.ctrl) && modifiers.contains(.alt) && modifiers.contains(.cmd)
    }

    var isReturnOrEsc: Bool { key == "return" || key == "esc" }
}

private let modifierAliases: [String: Modifier] = ["ctrl": .ctrl, "alt": .alt, "opt": .alt, "cmd": .cmd, "shift": .shift]

/// Digits by ANSI position (`scripts/smoke/kk.py` DIGIT).
private let digitCodes: [String: CGKeyCode] = [
    "1": 18, "2": 19, "3": 20, "4": 21, "5": 23, "6": 22, "7": 26, "8": 28, "9": 25, "0": 29,
]

private let letterCodes: [String: Int] = [
    "a": kVK_ANSI_A, "b": kVK_ANSI_B, "c": kVK_ANSI_C, "d": kVK_ANSI_D, "e": kVK_ANSI_E, "f": kVK_ANSI_F,
    "g": kVK_ANSI_G, "h": kVK_ANSI_H, "i": kVK_ANSI_I, "j": kVK_ANSI_J, "k": kVK_ANSI_K, "l": kVK_ANSI_L,
    "m": kVK_ANSI_M, "n": kVK_ANSI_N, "o": kVK_ANSI_O, "p": kVK_ANSI_P, "q": kVK_ANSI_Q, "r": kVK_ANSI_R,
    "s": kVK_ANSI_S, "t": kVK_ANSI_T, "u": kVK_ANSI_U, "v": kVK_ANSI_V, "w": kVK_ANSI_W, "x": kVK_ANSI_X,
    "y": kVK_ANSI_Y, "z": kVK_ANSI_Z,
]

/// F1–F9 by key code, so the MacBook's media-key fn layer does not matter (D1 §2b).
private let namedCodes: [String: CGKeyCode] = [
    "f1": 122, "f2": 120, "f3": 99, "f4": 118, "f5": 96, "f6": 97, "f7": 98, "f8": 100, "f9": 101,
    "left": 123, "right": 124, "down": 125, "up": 126,
    "grave": 50, "tab": 48, "space": 49, "esc": 53, "return": 36,
]

private let functionKeys: Set<String> = Set((1...9).map { "f\($0)" })

func keyCode(of key: String) -> CGKeyCode? {
    digitCodes[key] ?? namedCodes[key] ?? letterCodes[key].map { CGKeyCode($0) }
}

/// Parses `ctrl+alt+cmd+2` and the like; anything outside the grammar is a usage error.
func parseCombo(_ text: String) throws -> Combo {
    let tokens = text.split(separator: "+", omittingEmptySubsequences: false).map(String.init)
    guard let key = tokens.last, let code = keyCode(of: key) else {
        throw KhExit.usage("\(text) does not end in a key kh knows")
    }
    var seen: Set<Modifier> = []
    for token in tokens.dropLast() {
        guard let m = modifierAliases[token] else { throw KhExit.usage("\(token) in \(text) is not ctrl, alt, opt, cmd or shift") }
        guard seen.insert(m).inserted else { throw KhExit.usage("\(text) repeats \(m.rawValue)") }
    }
    return Combo(text: text, key: key, keyCode: code, modifiers: Modifier.allCases.filter(seen.contains))
}
