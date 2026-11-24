import AppKit

// KokoE2EWindow: the suite's own throwaway window (real-e2e spec, "Decisions the implementer takes"). One
// titled window with a 1×1 minimum size, at a title and CG frame the suite sets. It is used where a scenario
// checks a code path that must not depend on where macOS opens a real app's window, and as the key sink of
// the hotkeys-armed canary. Closing the window ends the process. It never activates itself.
//
//   KokoE2EWindow --title <t> [--frame x,y,w,h]   (CG points, origin at the main display's top-left)
//   KokoE2EWindow --selftest                       the pure frame table; exit 0 or 1

/// A CG frame as an AppKit frame, flipped with the main display's height (as kh's `cgRect(fromAppKit:)` and
/// scripts/smoke/probe.swift do the other way).
func cocoaFrame(fromCG r: CGRect, mainHeight: CGFloat) -> CGRect {
    CGRect(x: r.minX, y: mainHeight - r.maxY, width: r.width, height: r.height)
}

struct Options: Equatable {
    var title = "KokoE2EWindow"
    var frame: CGRect?
    var selftest = false
}

enum UsageError: Error, Equatable {
    case bad(String)
}

/// `x,y,w,h`, each a finite number, with a positive size.
func parseFrame(_ text: String) throws -> CGRect {
    let parts = text.split(separator: ",", omittingEmptySubsequences: false).map { Double($0) }
    guard parts.count == 4, let x = parts[0], let y = parts[1], let w = parts[2], let h = parts[3],
        [x, y, w, h].allSatisfy(\.isFinite), w > 0, h > 0
    else { throw UsageError.bad("a frame is x,y,w,h with a positive size, not \(text)") }
    return CGRect(x: x, y: y, width: w, height: h)
}

func parseOptions(_ argv: [String]) throws -> Options {
    var o = Options()
    var i = 0
    while i < argv.count {
        let a = argv[i]
        i += 1
        switch a {
        case "--selftest": o.selftest = true
        case "--title", "--frame":
            guard i < argv.count else { throw UsageError.bad("\(a) needs a value") }
            if a == "--title" { o.title = argv[i] } else { o.frame = try parseFrame(argv[i]) }
            i += 1
        // LaunchServices may add its own `-psn_…` argument.
        case let s where s.hasPrefix("-psn_"): continue
        default: throw UsageError.bad("unknown argument \(a)")
        }
    }
    return o
}

func runSelfTest() -> Bool {
    var cases = 0
    var failed: [String] = []
    func expect<T: Equatable>(_ name: String, _ want: T, _ got: T) {
        cases += 1
        if want != got { failed.append("\(name): expected \(want), got \(got)") }
    }
    let rule = "a CG frame converts to the Cocoa frame on the main display's height"
    let mainHeight: CGFloat = 956
    expect("\(rule): the main display", CGRect(x: 0, y: 0, width: 1470, height: 956), cocoaFrame(fromCG: CGRect(x: 0, y: 0, width: 1470, height: 956), mainHeight: mainHeight))
    expect("\(rule): a window on the main display", CGRect(x: 100, y: 356, width: 300, height: 400), cocoaFrame(fromCG: CGRect(x: 100, y: 200, width: 300, height: 400), mainHeight: mainHeight))
    expect("\(rule): the AW2724HF above at (-242,-1080)", CGRect(x: -242, y: 956, width: 1920, height: 1080), cocoaFrame(fromCG: CGRect(x: -242, y: -1080, width: 1920, height: 1080), mainHeight: mainHeight))
    expect("\(rule): a window on the AW2724HF", CGRect(x: -242, y: 1706, width: 400, height: 300), cocoaFrame(fromCG: CGRect(x: -242, y: -1050, width: 400, height: 300), mainHeight: mainHeight))
    expect("\(rule): a 1×1 window", CGRect(x: 10, y: 945, width: 1, height: 1), cocoaFrame(fromCG: CGRect(x: 10, y: 10, width: 1, height: 1), mainHeight: mainHeight))
    let back = cocoaFrame(fromCG: cocoaFrame(fromCG: CGRect(x: -242, y: -1050, width: 400, height: 300), mainHeight: mainHeight), mainHeight: mainHeight)
    expect("\(rule): the flip is its own inverse", CGRect(x: -242, y: -1050, width: 400, height: 300), back)

    let options = "--title and --frame parse, and a bad frame or an unknown argument is a usage error"
    expect("\(options): title and frame", Options(title: "sink", frame: CGRect(x: -242, y: -1050, width: 400, height: 300)), try? parseOptions(["--title", "sink", "--frame", "-242,-1050,400,300"]))
    expect("\(options): -psn is ignored", Options(title: "t"), try? parseOptions(["-psn_0_12345", "--title", "t"]))
    for bad in [["--frame", "1,2,3"], ["--frame", "1,2,0,4"], ["--frame", "a,b,c,d"], ["--title"], ["--size", "1"]] {
        expect("\(options): \(bad.joined(separator: " "))", nil, try? parseOptions(bad))
    }

    let reply: [String: Any] = ["ok": failed.isEmpty, "cases": cases, "failed": failed]
    if let data = try? JSONSerialization.data(withJSONObject: reply, options: [.sortedKeys]) {
        FileHandle.standardOutput.write(data + Data("\n".utf8))
    }
    return failed.isEmpty
}

final class Delegate: NSObject, NSApplicationDelegate {
    let options: Options
    var window: NSWindow?

    init(options: Options) {
        self.options = options
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let w = NSWindow(
            contentRect: CGRect(x: 200, y: 200, width: 400, height: 300),
            styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        w.title = options.title
        w.contentMinSize = CGSize(width: 1, height: 1)
        w.isRestorable = false
        w.isReleasedWhenClosed = false
        if let frame = options.frame, let main = NSScreen.screens.first {
            w.setFrame(cocoaFrame(fromCG: frame, mainHeight: main.frame.height), display: false)
        }
        // orderFront, not makeKeyAndOrderFront: the app stays in the background (no focus steal).
        w.orderFront(nil)
        window = w
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

let options: Options
do {
    options = try parseOptions(Array(CommandLine.arguments.dropFirst()))
} catch UsageError.bad(let detail) {
    FileHandle.standardError.write(Data("KokoE2EWindow: \(detail)\n".utf8))
    exit(64)
}
if options.selftest { exit(runSelfTest() ? 0 : 1) }

let app = NSApplication.shared
app.setActivationPolicy(.regular)
let delegate = Delegate(options: options)
app.delegate = delegate
app.run()
