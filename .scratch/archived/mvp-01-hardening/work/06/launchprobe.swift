// Launch probe for Issue 06 (outside the repository, no change to koko).
// usage: launchprobe <bundle-id> <seconds> -- <launch command...>
// Records t0, runs the launch command, then every 50 ms for <seconds> logs
// each layer-0 window of the new process (CGWindowList, top-left coords),
// the frontmost app, and when koko's state.json puts the window in a workspace.
import AppKit
import CoreGraphics

let args = CommandLine.arguments
guard args.count >= 5, let sep = args.firstIndex(of: "--") else {
    FileHandle.standardError.write("usage: launchprobe <bundle-id> <seconds> -- <cmd...>\n".data(using: .utf8)!)
    exit(2)
}
let bundle = args[1]
let duration = Double(args[2])!
let cmd = Array(args[(sep + 1)...])
let statePath = NSHomeDirectory() + "/Library/Application Support/dev.diegorv.koko-spaces/state.json"

func runningPIDs() -> Set<pid_t> {
    Set(NSWorkspace.shared.runningApplications.filter { $0.bundleIdentifier == bundle }.map(\.processIdentifier))
}
let before = runningPIDs()

func emit(_ obj: [String: Any]) {
    let d = try! JSONSerialization.data(withJSONObject: obj, options: [.sortedKeys])
    print(String(data: d, encoding: .utf8)!)
    fflush(stdout)
}

let t0 = Date()
func now() -> Double { (Date().timeIntervalSince(t0) * 1000).rounded() / 1000 }

let p = Process()
p.executableURL = URL(fileURLWithPath: "/usr/bin/env")
p.arguments = cmd
p.standardOutput = FileHandle.nullDevice
p.standardError = FileHandle.nullDevice
try p.run()
emit(["t": 0, "event": "launch", "cmd": cmd.joined(separator: " "), "preexisting": before.map { Int($0) }])

var pids = Set<pid_t>()
var lastFrame: [Int: String] = [:]
var joined = Set<Int>()
var lastFront = ""

while Date().timeIntervalSince(t0) < duration {
    RunLoop.current.run(until: Date().addingTimeInterval(0.05))
    let t = now()
    let current = runningPIDs().subtracting(before)
    for pid in current.subtracting(pids) {
        emit(["t": t, "event": "process", "pid": Int(pid)])
    }
    pids.formUnion(current)

    if let front = NSWorkspace.shared.frontmostApplication {
        let f = "\(front.bundleIdentifier ?? "?")#\(front.processIdentifier)"
        if f != lastFront {
            emit(["t": t, "event": "front", "app": f, "isProbedApp": pids.contains(front.processIdentifier)])
            lastFront = f
        }
    }

    guard !pids.isEmpty,
          let list = CGWindowListCopyWindowInfo([.optionAll, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]]
    else { continue }
    var seen = Set<Int>()
    for w in list {
        guard let pid = w[kCGWindowOwnerPID as String] as? pid_t, pids.contains(pid),
              (w[kCGWindowLayer as String] as? Int) == 0,
              let id = w[kCGWindowNumber as String] as? Int,
              let b = w[kCGWindowBounds as String] as? [String: Double]
        else { continue }
        let onscreen = (w[kCGWindowIsOnscreen as String] as? Bool) ?? false
        let alpha = (w[kCGWindowAlpha as String] as? Double) ?? 1
        let frame = "\(Int(b["X"]!)),\(Int(b["Y"]!)) \(Int(b["Width"]!))x\(Int(b["Height"]!)) on=\(onscreen) a=\(alpha)"
        seen.insert(id)
        if lastFrame[id] != frame {
            emit(["t": t, "event": lastFrame[id] == nil ? "window" : "frame", "id": id, "pid": Int(pid), "frame": frame])
            lastFrame[id] = frame
        }
    }
    for id in Set(lastFrame.keys).subtracting(seen) where lastFrame[id] != "gone" {
        emit(["t": t, "event": "gone", "id": id])
        lastFrame[id] = "gone"
    }

    // koko: when a window of these pids is a member of some workspace.
    if let data = FileManager.default.contents(atPath: statePath),
       let s = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
       let windows = s["windows"] as? [String: [String: Any]],
       let workspaces = s["workspaces"] as? [[String: Any]] {
        for (key, w) in windows {
            guard let binding = w["binding"] as? [String: Any],
                  let pid = binding["pid"] as? Int, pids.contains(pid_t(pid)),
                  let wid = binding["windowID"] as? Int, !joined.contains(wid) else { continue }
            if let ws = workspaces.first(where: { (($0["members"] as? [String: Any])?[key]) != nil }) {
                joined.insert(wid)
                emit(["t": t, "event": "koko-joined", "id": wid, "workspace": ws["name"] ?? "?", "key": key])
            }
        }
    }
}
emit(["t": now(), "event": "end"])
