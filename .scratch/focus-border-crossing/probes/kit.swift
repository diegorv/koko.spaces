// Shared code of the border-crossing probes (Issue 00), compiled with one experiment by run.sh.
// It creates only this process's own windows (the ring stand-in, and S in E3 and E8) and the
// helper apps probe-T and probe-C, which are copies of the same binary. The only thing it reads
// from other apps is the CoreGraphics on-screen window list. It makes no Accessibility call and
// sends no event; a helper raises or activates only its own window, and only when a step says so.
import AppKit

let kokoBundleID = "dev.diegorv.koko-spaces"

// MARK: - Start and log

/// Every probe calls this first. In a helper copy it runs the helper and never returns.
func probeStart(_ name: String) {
    let args = CommandLine.arguments
    if args.count > 1, args[1] == "helper" { runHelper(Array(args.dropFirst(2))) }
    // A running koko would manage the .regular helpers and refuse drags under a layer-0 ring.
    guard NSRunningApplication.runningApplications(withBundleIdentifier: kokoBundleID).isEmpty else {
        print("koko is running. Quit koko first, run the probe, and open koko again at the end of the session.")
        exit(1)
    }
    _ = NSApplication.shared
    // The ring's process is an agent app, as koko is (LSUIElement).
    NSApp.setActivationPolicy(.accessory)
    Log.open(name)
    Labels.byPID[getpid()] = "probe"
}

enum Log {
    static let start = Date()
    static var file: FileHandle?

    static func open(_ name: String) {
        let dir = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("logs")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let format = DateFormatter()
        format.dateFormat = "yyyyMMdd-HHmmss"
        let url = dir.appendingPathComponent("\(name)-\(format.string(from: Date())).log")
        FileManager.default.createFile(atPath: url.path, contents: nil)
        file = try? FileHandle(forWritingTo: url)
        say("log: \(url.path)")
        say("macOS \(ProcessInfo.processInfo.operatingSystemVersionString)")
        for screen in NSScreen.screens {
            say("screen \(screen.localizedName): \(screen.frame) (AppKit)")
        }
    }
}

/// Prints and logs one line, stamped with the milliseconds since the probe started.
func say(_ text: String) {
    let ms = Int(Date().timeIntervalSince(Log.start) * 1000)
    let line = String(format: "%7d ms  ", ms) + text
    print(line)
    Log.file?.write(Data((line + "\n").utf8))
}

// MARK: - The on-screen order

struct Listed {
    let id: Int
    let pid: pid_t
    let owner: String
    let layer: Int
    let bounds: CGRect
}

/// On-screen windows, front to back. Titles are not read.
func onScreen() -> [Listed] {
    let info =
        CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
        as? [[String: Any]] ?? []
    return info.map { w in
        let bounds = (w[kCGWindowBounds as String] as? NSDictionary).flatMap { CGRect(dictionaryRepresentation: $0) }
        return Listed(
            id: w[kCGWindowNumber as String] as? Int ?? 0,
            pid: pid_t(w[kCGWindowOwnerPID as String] as? Int ?? 0),
            owner: w[kCGWindowOwnerName as String] as? String ?? "?",
            layer: w[kCGWindowLayer as String] as? Int ?? 0,
            bounds: bounds ?? .zero)
    }
}

/// Names for the probe's windows in the logs: by window id first, then by owner pid.
enum Labels {
    static var byID: [Int: String] = [:]
    static var byPID: [pid_t: String] = [:]

    static func of(_ w: Listed) -> String {
        if let name = byID[w.id] { return name }
        if let name = byPID[w.pid] { return "\(name) (other window)" }
        return w.owner
    }
}

/// A window's frame in AppKit's global space, from its CG bounds; the first screen holds the origin of both.
func appKitFrame(of id: Int) -> NSRect? {
    guard let w = onScreen().first(where: { $0.id == id }), let height = NSScreen.screens.first?.frame.height
    else { return nil }
    return NSRect(x: w.bounds.minX, y: height - w.bounds.maxY, width: w.bounds.width, height: w.bounds.height)
}

// MARK: - The ring

/// Goes exactly where it is put, as koko's FocusBorderPanel does.
final class RingPanel: NSPanel {
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}

/// The border stand-in: koko's focus border panel (FocusBorder.swift) at the normal level, with a 6 pt magenta ring.
final class Ring {
    static let defaultFlags: NSWindow.CollectionBehavior = [.canJoinAllSpaces, .transient, .ignoresCycle]

    let panel: RingPanel
    private let content = NSView(frame: .zero)
    private(set) var target: Int?
    private var above = true
    private var shown = false

    init(flags: NSWindow.CollectionBehavior = Ring.defaultFlags) {
        panel = RingPanel(
            contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.level = .normal
        panel.ignoresMouseEvents = true
        panel.hasShadow = false
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = flags
        content.wantsLayer = true
        content.layer?.borderColor = CGColor(srgbRed: 1, green: 0, blue: 1, alpha: 1)
        panel.contentView = content
        say("ring created with flags \(Ring.describe(flags)); windowNumber before its first show: \(panel.windowNumber)")
    }

    static func describe(_ flags: NSWindow.CollectionBehavior) -> String {
        let names: [(NSWindow.CollectionBehavior, String)] = [
            (.canJoinAllSpaces, "joinAllSpaces"), (.transient, "transient"), (.stationary, "stationary"),
            (.ignoresCycle, "ignoresCycle"), (.managed, "managed"),
        ]
        return "{" + names.filter { flags.contains($0.0) }.map(\.1).joined(separator: ", ") + "}"
    }

    func setFlags(_ flags: NSWindow.CollectionBehavior) {
        panel.orderOut(nil)
        panel.collectionBehavior = flags
        say("ring flags now \(Ring.describe(flags))")
    }

    /// Frames the ring around `frame` (AppKit global): it reaches `outset` beyond the edge and is `stroke` wide.
    /// The default is koko's look: 6 pt centred on the edge, corner radius 12.
    func place(around frame: NSRect, outset: CGFloat = 3, stroke: CGFloat = 6, radius: CGFloat = 12) {
        content.layer?.borderWidth = stroke
        content.layer?.cornerRadius = radius
        panel.setFrame(frame.insetBy(dx: -outset, dy: -outset), display: true)
    }

    func orderAbove(_ id: Int) { order(above: true, id) }
    func orderBelow(_ id: Int) { order(above: false, id) }

    /// Orders the ring again on the side of its target it was last put on.
    func reorder() {
        guard let target else { return }
        order(above: above, target)
    }

    /// Frames the ring around the window's current frame in koko's look and orders it above it.
    func showAbove(_ id: Int) {
        guard let frame = appKitFrame(of: id) else {
            say("window \(id) is not on screen; ring not moved")
            return
        }
        place(around: frame)
        orderAbove(id)
    }

    private func order(above: Bool, _ id: Int) {
        target = id
        self.above = above
        panel.order(above ? .above : .below, relativeTo: id)
        Labels.byID[panel.windowNumber] = "RING"
        if !shown {
            shown = true
            say("ring windowNumber after its first show: \(panel.windowNumber)")
        }
    }

    /// One line: where the ring is in the on-screen list relative to its target.
    func relation(_ list: [Listed] = onScreen()) -> String {
        guard let i = list.firstIndex(where: { $0.id == panel.windowNumber }) else { return "ring not on screen" }
        let front = i > 0 ? Labels.of(list[i - 1]) : "-"
        let behind = i + 1 < list.count ? Labels.of(list[i + 1]) : "-"
        let firstOfLayer = list.firstIndex(where: { $0.layer == list[i].layer }) == i
        var text = "ring #\(i) layer \(list[i].layer); in front of it: \(front); behind it: \(behind)"
        if let target {
            let name = Labels.byID[target] ?? "\(target)"
            if let t = list.firstIndex(where: { $0.id == target }) {
                text += "; directly \(above ? "above" : "below") \(name): "
                text += (above ? t == i + 1 : t == i - 1) ? "yes" : "no (\(name) is #\(t))"
            } else {
                text += "; target \(name) not on screen"
            }
        }
        return text + "; front of its layer: \(firstOfLayer ? "yes" : "no")"
    }

    var isDirectlyAboveTarget: Bool {
        let list = onScreen()
        guard let target, let i = list.firstIndex(where: { $0.id == panel.windowNumber }), i + 1 < list.count
        else { return false }
        return list[i + 1].id == target
    }

    /// Logs the layer-0 windows and every labelled window (by id, or by owner pid at any layer) front to back,
    /// down to one past the lowest labelled one, then the ring's relation.
    func log(_ step: String) {
        let list = onScreen()
        say("--- \(step)")
        func labelled(_ w: Listed) -> Bool { Labels.byID[w.id] != nil || Labels.byPID[w.pid] != nil }
        let rows = list.filter { $0.layer == 0 || labelled($0) }
        let last = rows.lastIndex(where: labelled).map { min($0 + 1, rows.count - 1) } ?? 7
        for (n, w) in rows.prefix(last + 1).enumerated() {
            say("    #\(n) id \(w.id) layer \(w.layer) \(Labels.of(w)) \(Int(w.bounds.width))x\(Int(w.bounds.height))")
        }
        say("    \(relation(list))")
    }

    /// Logs the relation, orders again, logs the relation, and logs the whole order 200 ms later.
    func reorderLogged(_ cause: String) {
        say("\(cause), before order: \(relation())")
        reorder()
        say("\(cause), right after order: \(relation())")
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(200)) { self.log("\(cause), 200 ms after order") }
    }

    /// E2's re-order schedule: orders at 0, 50, 100 and 200 ms from now, with the relation before and after each.
    func reorderSchedule(_ cause: String) {
        for delay in [0, 50, 100, 200] {
            DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(delay)) {
                say("\(cause) +\(delay) ms, before order: \(self.relation())")
                self.reorder()
                say("\(cause) +\(delay) ms, after order: \(self.relation())")
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(500)) { self.log("\(cause) +500 ms, no order") }
    }
}

// MARK: - Helper apps, seen from the probe

/// Frames for T and C on a screen: C overlaps T's right edge.
func helperFrames(on screen: NSScreen? = NSScreen.screens.first) -> (t: NSRect, c: NSRect) {
    let area = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
    let t = NSRect(x: area.minX + 40, y: area.minY + 120, width: 560, height: 400)
    return (t, NSRect(x: t.maxX - 100, y: t.minY + 80, width: 360, height: 260))
}

var helpers: [Helper] = []

/// One helper app (probe-T or probe-C), driven by lines on its stdin; it answers each line with one line.
final class Helper {
    let name: String
    private let process = Process()
    private let input = Pipe()
    private let output = Pipe()
    /// The reader thread fills `lines`; the main thread takes them. Not through the main queue: `wait()`
    /// runs inside a main-queue block (a step), and no other main-queue block runs until it returns.
    private let lock = NSLock()
    private var pending = ""
    private var lines: [String] = []
    private(set) var windowID = 0
    var pid: pid_t { process.processIdentifier }

    init(_ name: String, frame: NSRect) {
        self.name = name
        let exe = Bundle.main.executableURL!.deletingLastPathComponent().appendingPathComponent("probe-\(name)")
        process.executableURL = exe
        process.arguments = ["helper", name] + [frame.minX, frame.minY, frame.width, frame.height].map { "\($0)" }
        process.standardInput = input
        process.standardOutput = output
        output.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            guard !data.isEmpty else {
                handle.readabilityHandler = nil
                return
            }
            self?.receive(data)
        }
        do { try process.run() } catch {
            say("could not start \(exe.path): \(error)")
            exit(1)
        }
        helpers.append(self)
        Labels.byPID[pid] = name
        let reply = wait()
        say("\(name) started, pid \(pid): \(reply)")
        if let frame = appKitFrame(of: windowID) { say("\(name) window frame \(frame) (AppKit)") }
    }

    /// Sends one command and returns the helper's answer.
    @discardableResult
    func call(_ command: String) -> String {
        input.fileHandleForWriting.write(Data((command + "\n").utf8))
        let reply = wait()
        say("\(name) \(command): \(reply)")
        return reply
    }

    private func receive(_ data: Data) {
        lock.lock()
        defer { lock.unlock() }
        pending += String(decoding: data, as: UTF8.self)
        while let newline = pending.firstIndex(of: "\n") {
            lines.append(String(pending[..<newline]))
            pending = String(pending[pending.index(after: newline)...])
        }
    }

    /// Spins the run loop until the helper answers; labels the windows it reports ("ready 123", "child 124").
    private func wait() -> String {
        let deadline = Date().addingTimeInterval(10)
        var answer = takeLine()
        while answer == nil, Date() < deadline {
            RunLoop.main.run(until: Date().addingTimeInterval(0.01))
            answer = takeLine()
        }
        guard let reply = answer else { return "no answer in 10 s" }
        let words = reply.split(separator: " ")
        if words.count >= 2, let id = Int(words[1]) {
            if words[0] == "ready" {
                windowID = id
                Labels.byID[id] = name
            } else {
                Labels.byID[id] = "\(name) \(words[0])"
            }
        }
        return reply
    }

    private func takeLine() -> String? {
        lock.lock()
        defer { lock.unlock() }
        return lines.isEmpty ? nil : lines.removeFirst()
    }

    func quit() { process.terminate() }
}

/// Logs every app activation; `handler` runs after the log line.
func onActivation(_ handler: @escaping (NSRunningApplication) -> Void = { _ in }) {
    NSWorkspace.shared.notificationCenter.addObserver(
        forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
    ) { note in
        guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
        say("activated: \(app.localizedName ?? "?") pid \(app.processIdentifier)")
        handler(app)
    }
}

/// The front on-screen Chrome window (not a bubble), labelled "Chrome"; its other windows log as Chrome's.
func chromeWindowID() -> Int? {
    guard let w = onScreen().first(where: { $0.owner == "Google Chrome" && $0.layer == 0 && $0.bounds.height > 200 })
    else { return nil }
    Labels.byID[w.id] = "Chrome"
    Labels.byPID[w.pid] = "Chrome"
    return w.id
}

/// A normal window of the probe's own process, as koko's Settings window is; labelled "S".
func openOwnWindow(_ frame: NSRect) -> NSWindow {
    let window = NSWindow(
        contentRect: frame, styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
    window.title = "S (stand-in for koko's Settings)"
    window.isReleasedWhenClosed = false
    window.orderFrontRegardless()
    Labels.byID[window.windowNumber] = "S"
    return window
}

// MARK: - Steps

struct Step {
    /// What happens on Enter, and what the owner does after it.
    let text: String
    let run: () -> Void

    init(_ text: String, _ run: @escaping () -> Void) {
        self.text = text
        self.run = run
    }
}

/// Runs `setup`, then one step per Enter. A line typed before Enter is logged as the owner's note on what
/// the screen shows now. The last Enter ends the probe and quits the helpers.
func runSteps(setup: @escaping () -> Void, _ steps: [Step]) -> Never {
    var next = 0
    func prompt() {
        if next < steps.count {
            print("\n[\(next + 1)/\(steps.count)] On Enter: \(steps[next].text)")
        } else {
            print("\nLast: on Enter the probe ends and quits its helpers.")
        }
        print("Type a note on what you see now (optional), then press Enter.")
    }
    func handle(_ line: String) {
        if !line.isEmpty { say("note: \(line)") }
        guard next < steps.count else {
            helpers.forEach { $0.quit() }
            say("done. Open koko again when the session ends.")
            exit(0)
        }
        say("step \(next + 1): \(steps[next].text)")
        steps[next].run()
        next += 1
        prompt()
    }
    Thread {
        while let line = readLine() { DispatchQueue.main.async { handle(line) } }
        DispatchQueue.main.async { handle("") }
    }.start()
    DispatchQueue.main.async {
        setup()
        prompt()
    }
    NSApp.run()
    exit(0)
}

// MARK: - The helper app itself (runs in probe-T and probe-C)

/// Prints one answer line to the probe at once (stdout is a pipe, so it is flushed by hand).
private func reply(_ text: String) {
    print(text)
    fflush(stdout)
}

private final class HelperApp {
    let name: String
    let frame: NSRect
    var window: NSWindow!
    var sheet: NSWindow?

    init(name: String, frame: NSRect) {
        self.name = name
        self.frame = frame
    }

    func openWindow() {
        window = NSWindow(
            contentRect: frame, styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered,
            defer: false)
        window.title = "\(name) (probe helper)"
        window.isReleasedWhenClosed = false
        window.collectionBehavior = [.managed, .fullScreenPrimary]
        // Text to type in and scroll (E2, E3).
        let scroll = NSTextView.scrollableTextView()
        if let text = scroll.documentView as? NSTextView {
            text.string = (1...200).map { "\(name) line \($0)" }.joined(separator: "\n")
        }
        window.contentView = scroll
        window.setFrame(frame, display: true)
        // In front without activating, so the terminal keeps the keyboard.
        window.orderFrontRegardless()
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(300)) {
            reply("ready \(self.window.windowNumber)")
        }
    }

    func handle(_ line: String) {
        let words = line.split(separator: " ")
        switch words.first ?? "" {
        case "child":
            // Over T's bottom edge, reaching past it, away from C.
            let rect = NSRect(x: frame.minX + 60, y: frame.minY - 50, width: 240, height: 130)
            let child = NSWindow(contentRect: rect, styleMask: [.titled], backing: .buffered, defer: false)
            child.title = "\(name) child"
            child.isReleasedWhenClosed = false
            window.addChildWindow(child, ordered: .above)
            later(300) { reply("child \(child.windowNumber)") }
        case "sheet":
            // As wide as T, so its sides lie on T's edges, where the ring's inner half is.
            let sheet = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: window.frame.width, height: 150), styleMask: [.titled],
                backing: .buffered, defer: false)
            self.sheet = sheet
            window.beginSheet(sheet)
            later(600) { reply("sheet \(sheet.windowNumber)") }
        case "front":
            window.orderFrontRegardless()
            later(100) { reply("front") }
        case "raise":
            // Stands in for koko's focus effect: raise and activate, then report as soon as the calls return.
            let start = Date()
            NSApp.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
            window.orderFrontRegardless()
            let ms = Int(Date().timeIntervalSince(start) * 1000)
            reply("raised: calls returned after \(ms) ms; active when they returned: \(NSApp.isActive)")
        case "close":
            window.close()
            later(300) { reply("closed") }
        case "reopen":
            openWindow()
        case "mini":
            window.miniaturize(nil)
            later(1000) { reply("minimized: \(self.window.isMiniaturized)") }
        case "unmini":
            window.deminiaturize(nil)
            later(1000) { reply("unminimized") }
        case "hide":
            NSApp.hide(nil)
            later(500) { reply("hidden: \(NSApp.isHidden)") }
        case "unhide":
            NSApp.unhideWithoutActivation()
            later(500) { reply("unhidden") }
        case "fullscreen":
            window.toggleFullScreen(nil)
            later(2000) { reply("fullscreen: \(self.window.styleMask.contains(.fullScreen))") }
        case "alpha":
            window.alphaValue = CGFloat(Double(words.dropFirst().first ?? "1") ?? 1)
            reply("alpha \(window.alphaValue)")
        default:
            reply("unknown command \(line)")
        }
    }

    private func later(_ ms: Int, _ work: @escaping () -> Void) {
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(ms), execute: work)
    }
}

/// The helper's main: a .regular app (⌘Tab, ⌘` and the Dock ignore accessory apps) with one window.
/// It ends when the probe closes its stdin.
private func runHelper(_ args: [String]) -> Never {
    let numbers = args.dropFirst().compactMap { Double($0) }
    guard let name = args.first, numbers.count == 4 else {
        print("usage: helper <name> <x> <y> <width> <height>")
        exit(2)
    }
    let app = NSApplication.shared
    app.setActivationPolicy(.regular)
    let helper = HelperApp(name: name, frame: NSRect(x: numbers[0], y: numbers[1], width: numbers[2], height: numbers[3]))
    DispatchQueue.main.async { helper.openWindow() }
    Thread {
        while let line = readLine() { DispatchQueue.main.async { helper.handle(line) } }
        exit(0)
    }.start()
    app.run()
    exit(0)
}
