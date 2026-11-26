import CoreGraphics
import Foundation

// `kh mouse`: paced drags through koko's mouse tap, a click on bare desktop and a pointer move (ports of
// scripts/smoke/drag.swift and scripts/smoke/pointer.swift). ⇧ during a drag is a real shift key event,
// because koko reads `CGEventSource.flagsState(.combinedSessionState)`, not the mouse events' flags (R2 F4).

func mouseCommand(_ argv: [String]) throws -> [String: Any] {
    guard let sub = argv.first else { throw KhExit.usage("kh mouse needs a subcommand\n\(usageText)") }
    let rest = Array(argv.dropFirst())
    switch sub {
    case "drag": return try mouseDrag(try parseDrag(rest))
    case "click":
        let a = try Args(rest, valued: ["desktop"])
        _ = try a.exactly(0, "only --desktop x,y")
        return try clickDesktop(try parsePoint(try a.required("desktop")))
    case "move":
        let point = try parsePoint(try Args(rest).exactly(1, "one point x,y")[0])
        try post(mouseEvent(.mouseMoved, at: point))
        return ["ok": true, "point": pointJSON(point)]
    default: throw KhExit.usage("unknown subcommand mouse \(sub)\n\(usageText)")
    }
}

private func sleepMs(_ ms: Int) {
    if ms > 0 { usleep(useconds_t(ms * 1000)) }
}

private func clickDesktop(_ point: CGPoint) throws -> [String: Any] {
    // With "Click wallpaper to reveal desktop" set to Always, the click slides every window aside, and koko
    // would see moved windows right before the step under test (pointer.swift:7-10).
    let wallpaper = windowManagerValue("EnableStandardClickToShowDesktop")
    guard wallpaper == 0 else {
        throw KhExit.refused("click_wallpaper_on", detail: ["EnableStandardClickToShowDesktop": orNull(wallpaper)])
    }
    if let hit = topWindow(at: point) {
        throw KhExit.refused("hits_window", detail: ["window": Int(hit.id), "bundle": orNull(bundleOf(hit.pid))])
    }
    try post(mouseEvent(.mouseMoved, at: point))
    sleepMs(150)
    try post(mouseEvent(.leftMouseDown, at: point))
    sleepMs(80)
    try post(mouseEvent(.leftMouseUp, at: point))
    return ["ok": true, "point": pointJSON(point)]
}

private func kokoWindows(_ pid: pid_t?, in list: [CGWin]) -> Any {
    guard let pid else { return NSNull() }
    return list.filter { $0.pid == pid }.map { ["id": Int($0.id), "layer": $0.layer, "frame": rectJSON($0.frame)] as [String: Any] }
}

private func monotonicMs() -> Double {
    Double(DispatchTime.now().uptimeNanoseconds) / 1_000_000
}

private func sleepUntil(_ deadlineMs: Double) {
    let ms = msUntil(deadlineMs, nowMs: monotonicMs())
    if ms > 0 { usleep(useconds_t(ms * 1000)) }
}

private func mouseDrag(_ o: DragOptions) throws -> [String: Any] {
    guard let target = cgWindow(o.window) else { throw KhExit.failed("not found", detail: ["id": Int(o.window)]) }
    if !o.allowProtected {
        // Herdr may be moved and snapped, but only when the caller says so (owner decision 1).
        for w in [topWindow(at: o.from), target].compactMap({ $0 }) where isProtected(bundle: bundleOf(w.pid)) {
            throw KhExit.refused("protected_window", detail: ["window": Int(w.id), "bundle": orNull(bundleOf(w.pid))])
        }
    }
    let ownIDs = Set(cgWindows().filter { $0.pid == target.pid && $0.layer == 0 }.map(\.id))
    // An edge press also lands in the resize area of any window just past it; the timeline records their frames.
    var neighbours: [CGWin] = []
    if o.kind == .edge {
        let onScreen = cgWindows(onScreenOnly: true)
        // Refused before any event: the caller focuses the target first, so its own edge takes the press.
        if let front = neighbourInFront(of: o.window, at: o.from, in: onScreen) {
            throw KhExit.refused(
                "neighbour_in_front",
                detail: ["window": Int(front.id), "bundle": orNull(bundleOf(front.pid)), "frame": rectJSON(front.frame)])
        }
        neighbours = edgeNeighbours(of: o.window, at: o.from, in: onScreen)
    }
    let neighbourIDs = Set(neighbours.map(\.id))
    func nearJSON(_ list: [CGWin]) -> [[String: Any]] {
        list.filter { neighbourIDs.contains($0.id) }.map { ["id": Int($0.id), "frame": rectJSON($0.frame)] }
    }
    let toggles = o.shift.phases.map { phaseSteps($0, stepCount: o.steps.count) } ?? [:]
    let start = Date()
    var timeline: [[String: Any]] = []
    var shiftPhases: [[String: Any]] = []
    var shiftDown = false
    var flags: CGEventFlags { shiftDown ? .maskShift : [] }

    func setShift(_ down: Bool) throws {
        guard down != shiftDown else { return }
        shiftDown = down
        if down { try pressModifier(.shift, flags: .maskShift) } else { try liftModifier(.shift, flags: []) }
        shiftPhases.append(["shift": down ? "down" : "up", "t": epochMs() - epochMs(start)])
    }

    /// Back to the start and let go: the window never moved the 4 pt koko needs, so koko ignores it.
    func giveUp(_ code: String, _ detail: [String: Any]) throws -> Never {
        try? post(mouseEvent(.leftMouseDragged, at: o.from, flags: flags))
        try? post(mouseEvent(.leftMouseUp, at: o.from, flags: flags))
        if shiftDown { try? liftModifier(.shift, flags: []) }
        releaseHeld()
        var d = detail
        d["timeline"] = timeline
        throw KhExit.refused(code, detail: d)
    }

    try post(mouseEvent(.mouseMoved, at: o.from))
    sleepMs(o.downMs)
    if o.shift == .hold { try setShift(true) }
    try post(mouseEvent(.leftMouseDown, at: o.from, flags: flags))
    let checkAt =
        o.kind == .edge
        ? edgeCheckStep(followAfter: o.followAfter, stepMs: o.stepMs, stepCount: o.steps.count)
        : min(o.followAfter, o.steps.count) - 1
    let pacedFrom = monotonicMs()
    // The reads run at the end of each step, so the window has had the step to follow; they start what the
    // last ones cost before the step ends, and the step still takes step-ms.
    var readCostMs = 0.0
    for (i, p) in o.steps.enumerated() {
        let stepEnd = stepEndMs(pacedFromMs: pacedFrom, step: i, stepMs: o.stepMs)
        if let down = toggles[i] { try setShift(down) }
        try post(mouseEvent(.leftMouseDragged, at: p, flags: flags))
        sleepUntil(stepEnd - readCostMs)
        let readStart = monotonicMs()
        let now = cgWindow(o.window)
        // One on-screen list per step: a torn-off tab is on screen, and ownIDs already holds the target pid's
        // off-screen windows. koko's overlay and border count only while shown. The full `.optionAll` list
        // costs several times as much, enough to stretch a step past step-ms.
        let onScreen = cgWindows(onScreenOnly: true)
        readCostMs = monotonicMs() - readStart
        var entry: [String: Any] = [
            "t": epochMs() - epochMs(start), "x": Double(p.x), "y": Double(p.y), "frame": orNull(now.map { rectJSON($0.frame) }),
            "shift": shiftDown, "koko": kokoWindows(o.watchPid, in: onScreen),
        ]
        if o.kind == .edge { entry["near"] = nearJSON(onScreen) }
        timeline.append(entry)
        // A Chrome tab torn off into a new window would be dropped somewhere else.
        if let torn = onScreen.first(where: { $0.pid == target.pid && $0.layer == 0 && !ownIDs.contains($0.id) }) {
            try giveUp("tear_off", ["window": Int(torn.id)])
        }
        if i == checkAt {
            let frame = now?.frame ?? .null
            let delta = CGVector(dx: p.x - o.from.x, dy: p.y - o.from.y)
            let before = i == 0 ? o.from : o.steps[i - 1]
            let lastStep = CGVector(dx: p.x - before.x, dy: p.y - before.y)
            switch o.kind {
            case .move where frame.isNull || !windowFollows(startOrigin: target.frame.origin, origin: frame.origin, cursorDelta: delta, lastStep: lastStep):
                try giveUp("window_not_following", ["start": rectJSON(target.frame), "cursorDelta": ["dx": Double(delta.dx), "dy": Double(delta.dy)]])
            case .edge where frame.isNull || !edgeResized(startSize: target.frame.size, size: frame.size):
                try giveUp("no_resize", ["start": rectJSON(target.frame), "nearStart": nearJSON(neighbours)])
            default: break
            }
        }
        sleepUntil(stepEnd)
    }
    // koko's drop highlight needs a hover over the target.
    sleepMs(o.dwellMs)
    let dropped = cgWindow(o.window).map { rectJSON($0.frame) }
    try post(mouseEvent(.leftMouseUp, at: o.to, flags: flags))
    if shiftDown {
        sleepMs(o.shiftUpMs)
        try setShift(false)
    }
    return ["ok": true, "followed": true, "timeline": timeline, "droppedFrame": orNull(dropped), "shiftPhases": shiftPhases]
}
