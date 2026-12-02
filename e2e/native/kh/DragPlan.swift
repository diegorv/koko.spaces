import CoreGraphics
import Foundation

// The pure half of `kh mouse drag` (D3 item 2): the dragged points, the ⇧ phases, and the follow and resize
// checks, as plain values so `selftest` covers them.

/// One ⇧ toggle at a fraction of the dragged steps.
struct ShiftPhase: Equatable {
    let down: Bool
    let at: Double
}

enum ShiftMode: Equatable {
    case none
    /// ⇧ down before mouse-down, up `shift-up-ms` after mouse-up.
    case hold
    /// ⇧ toggled at fractions of the dragged steps, starting with a key-down.
    case phases([ShiftPhase])

    var phases: [ShiftPhase]? {
        if case .phases(let p) = self { return p }
        return nil
    }
}

/// koko polls the modifier state at 30 Hz, so a shorter phase may never be seen.
let minPhaseMs = 150.0

/// `none`, `hold` or `phases:down@0,up@0.4,down@0.75`: toggles that alternate from `down`, at fractions that
/// rise strictly within [0, 1).
func parseShift(_ text: String) throws -> ShiftMode {
    if text == "none" { return .none }
    if text == "hold" { return .hold }
    guard text.hasPrefix("phases:") else { throw KhExit.usage("--shift takes none, hold or phases:<list>, not \(text)") }
    var phases: [ShiftPhase] = []
    for item in text.dropFirst("phases:".count).split(separator: ",", omittingEmptySubsequences: false) {
        let parts = item.split(separator: "@", omittingEmptySubsequences: false)
        guard parts.count == 2, parts[0] == "down" || parts[0] == "up", let at = Double(parts[1]), at >= 0, at < 1 else {
            throw KhExit.usage("a shift phase is down@<fraction> or up@<fraction> with 0 ≤ fraction < 1, not \(item)")
        }
        let down = parts[0] == "down"
        guard down == (phases.count % 2 == 0) else { throw KhExit.usage("shift phases alternate, starting with down: \(text)") }
        if let last = phases.last, at <= last.at { throw KhExit.usage("shift phase fractions must rise: \(text)") }
        phases.append(ShiftPhase(down: down, at: at))
    }
    return .phases(phases)
}

/// Every stretch between toggles, from the first dragged step to mouse-up (the last one includes the
/// dwell), lasts at least `minPhaseMs`.
func validatePhases(_ phases: [ShiftPhase], draggedMs: Double, dwellMs: Double) throws {
    var bounds = phases.map { $0.at * draggedMs }
    if bounds.first != 0 { bounds.insert(0, at: 0) }
    bounds.append(draggedMs + dwellMs)
    for i in bounds.indices.dropFirst() where bounds[i] - bounds[i - 1] < minPhaseMs {
        throw KhExit.usage("a shift phase lasts \(Int(bounds[i] - bounds[i - 1])) ms; koko needs at least \(Int(minPhaseMs)) ms to see it")
    }
}

/// The dragged step at which each toggle is posted (before that step's event).
func phaseSteps(_ phases: [ShiftPhase], stepCount: Int) -> [Int: Bool] {
    var at: [Int: Bool] = [:]
    for p in phases { at[min(stepCount - 1, Int((p.at * Double(stepCount)).rounded()))] = p.down }
    return at
}

/// The dragged points: one step of `firstStep` (past koko's 4 pt threshold), then even steps of at most
/// `maxStep`, the last exactly on `to`.
func dragSteps(from: CGPoint, to: CGPoint, firstStep: Double, maxStep: Double) -> [CGPoint] {
    let dx = Double(to.x - from.x)
    let dy = Double(to.y - from.y)
    let distance = hypot(dx, dy)
    guard distance > firstStep else { return [to] }
    let ux = dx / distance
    let uy = dy / distance
    let first = CGPoint(x: Double(from.x) + ux * firstStep, y: Double(from.y) + uy * firstStep)
    let rest = distance - firstStep
    let count = Int((rest / maxStep).rounded(.up))
    var points = [first]
    for i in 1...count {
        if i == count {
            points.append(to)
        } else {
            let d = firstStep + rest * Double(i) / Double(count)
            points.append(CGPoint(x: Double(from.x) + ux * d, y: Double(from.y) + uy * d))
        }
    }
    return points
}

/// When drag step `step` (0-based) ends. Steps sit on a grid from the first one, so a step whose window
/// reads ran long is made up by the next, and the drag lasts `steps × step-ms`, which kh.ts's timeout assumes.
func stepEndMs(pacedFromMs: Double, step: Int, stepMs: Int) -> Double {
    pacedFromMs + Double((step + 1) * stepMs)
}

/// The wait until `deadlineMs`, or nothing when it has passed.
func msUntil(_ deadlineMs: Double, nowMs: Double) -> Double {
    max(0, deadlineMs - nowMs)
}

/// A title-bar drag moved the window: its origin moved by the cursor's delta, give or take the last step's
/// length and 2 pt on each axis. Windows on the owner's Mac read one step behind or ahead of the cursor
/// (live run 1, Issue 22); a window that grabbed nothing stays more than a step behind by step 3.
func windowFollows(startOrigin: CGPoint, origin: CGPoint, cursorDelta: CGVector, lastStep: CGVector) -> Bool {
    abs(origin.x - startOrigin.x - cursorDelta.dx) <= abs(lastStep.dx) + 2
        && abs(origin.y - startOrigin.y - cursorDelta.dy) <= abs(lastStep.dy) + 2
}

/// An edge drag resized the window: its width or height changed by more than 2 pt.
func edgeResized(startSize: CGSize, size: CGSize) -> Bool {
    abs(size.width - startSize.width) > 2 || abs(size.height - startSize.height) > 2
}

/// `--step-ms`'s default, the pacing `--follow-after` counts its steps in.
let defaultStepMs = 16

/// The step (0-based) at which an edge drag checks its resize: the first one, not before step `followAfter`, that
/// ends as long after the first dragged step as `followAfter` default steps do, else the last step. A window
/// needs that time to start resizing: at --step-ms 8, step 3 came too soon (probe run 1d, P14).
func edgeCheckStep(followAfter: Int, stepMs: Int, stepCount: Int) -> Int {
    (0..<stepCount).first { $0 >= followAfter - 1 && ($0 + 1) * stepMs >= followAfter * defaultStepMs } ?? stepCount - 1
}

/// How long an edge drag that read no resize waits, with the mouse still down and no event posted, for the window
/// to resize late before it gives up. A window may follow a drag step after kh's check (zones-01 run
/// 20261202-102301: Chrome-A followed the last step about 50 ms after the press; in 104752, about 115 ms after
/// it). koko latches a late resize it sees during a drag, so a refused drag the window then follows would land
/// as a drop: kh lets such a drag go on instead, and no event goes out while it waits.
let lateResizeWaitMs = 300.0

enum LateResize: Equatable {
    case wait, followed, gaveUp
}

/// What an edge drag that read no resize does next: `followed` once a read shows the window resized, `gaveUp` once
/// a read at `waitMs` or later has not. `reads` are ms after the check, in order; nil is a window gone.
func lateResize(reads: [(ms: Double, size: CGSize?)], startSize: CGSize, waitMs: Double) -> LateResize {
    guard let last = reads.last else { return .wait }
    if let size = last.size, edgeResized(startSize: startSize, size: size) { return .followed }
    return last.ms >= waitMs ? .gaveUp : .wait
}

/// How far past its bounds a window may take a press as a resize: koko's `DragTuning.resizeMargin`.
let resizeMargin: CGFloat = 6

/// The windows an edge press at `point` may resize besides the target: every visible layer-0 window whose frame,
/// grown by `resizeMargin`, holds the point, in the list's order.
func edgeNeighbours(of target: CGWindowID, at point: CGPoint, in list: [CGWin]) -> [CGWin] {
    list.filter {
        $0.id != target && $0.layer == 0 && $0.alpha > 0
            && $0.frame.insetBy(dx: -resizeMargin, dy: -resizeMargin).contains(point)
    }
}

/// A neighbour in front of the target in the front-to-back on-screen list, whose resize area past its own edge
/// may take the press (probe run 1c, Issue 22: P14 pressed 2 pt inside window 1, flush against window 2 in
/// front, and window 1 never resized). A target missing from the list is behind every window.
func neighbourInFront(of target: CGWindowID, at point: CGPoint, in list: [CGWin]) -> CGWin? {
    let targetAt = list.firstIndex { $0.id == target } ?? list.endIndex
    return edgeNeighbours(of: target, at: point, in: Array(list[..<targetAt])).first
}

enum DragKind: String {
    case move, edge
}

/// A parsed `mouse drag`, with its points computed and its ⇧ phases checked against its timing.
struct DragOptions {
    let window: CGWindowID
    let from: CGPoint
    let to: CGPoint
    let kind: DragKind
    let shift: ShiftMode
    let watchPid: pid_t?
    let allowProtected: Bool
    let downMs: Int
    let stepMs: Int
    let dwellMs: Int
    let shiftUpMs: Int
    let followAfter: Int
    let steps: [CGPoint]
}

func parseDrag(_ argv: [String]) throws -> DragOptions {
    let a = try Args(
        argv,
        valued: [
            "window", "from", "to", "kind", "shift", "watch-pid", "down-ms", "first-step", "max-step", "step-ms",
            "dwell-ms", "shift-up-ms", "follow-after",
        ],
        bare: ["allow-protected"])
    _ = try a.exactly(0, "only options")
    guard let kind = DragKind(rawValue: a.values["kind"] ?? "move") else { throw KhExit.usage("--kind takes move or edge") }
    let shift = try parseShift(a.values["shift"] ?? "none")
    let firstStep = try a.double("first-step") ?? 6
    let maxStep = try a.double("max-step") ?? 8
    let ms = { (name: String, value: Int) throws -> Int in
        let n = try a.int(name) ?? value
        guard n >= 0 else { throw KhExit.usage("--\(name) cannot be negative") }
        return n
    }
    let stepMs = try ms("step-ms", defaultStepMs)
    let dwellMs = try ms("dwell-ms", 250)
    let followAfter = try ms("follow-after", 3)
    guard firstStep > 4, maxStep > 0, followAfter > 0 else {
        throw KhExit.usage("--first-step must pass koko's 4 pt threshold, and --max-step and --follow-after must be positive")
    }
    let from = try parsePoint(try a.required("from"))
    let to = try parsePoint(try a.required("to"))
    guard from != to else { throw KhExit.usage("--from and --to are the same point") }
    let steps = dragSteps(from: from, to: to, firstStep: firstStep, maxStep: maxStep)
    if let phases = shift.phases {
        try validatePhases(phases, draggedMs: Double(steps.count * stepMs), dwellMs: Double(dwellMs))
    }
    return DragOptions(
        window: try parseWindowID(try a.required("window")), from: from, to: to, kind: kind, shift: shift,
        watchPid: try a.values["watch-pid"].map(parsePid), allowProtected: a.has("allow-protected"),
        downMs: try ms("down-ms", 150), stepMs: stepMs, dwellMs: dwellMs, shiftUpMs: try ms("shift-up-ms", 200),
        followAfter: followAfter, steps: steps)
}
