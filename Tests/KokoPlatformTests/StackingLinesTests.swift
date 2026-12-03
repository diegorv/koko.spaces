import KokoCore
import KokoPlatform
import Testing

private let laptopID = DisplayID(uuid: "37D8832A", index: 0)
private let aboveID = DisplayID(uuid: "9C1F04B2", index: 0)
private let laptop = Display(
    id: laptopID, frame: Frame(x: 0, y: 0, width: 1512, height: 982),
    visibleFrame: Frame(x: 0, y: 33, width: 1512, height: 949), isMain: true, isBuiltIn: true)
private let above = Display(
    id: aboveID, frame: Frame(x: 0, y: -1080, width: 1920, height: 1080),
    visibleFrame: Frame(x: 0, y: -1080, width: 1920, height: 1080), isMain: false)
private let kokoPID: Int32 = 900
private let onLaptop = Frame(x: 40, y: 60, width: 800, height: 500)
private let onAbove = Frame(x: 100, y: -900, width: 800, height: 500)

/// A tracked window `key` of `pid` with CoreGraphics id `cg` on `display`.
private func tracked(_ key: Int, pid: Int32, cg: UInt32, on display: DisplayID) -> TrackedWindow {
    TrackedWindow(
        key: WindowKey(rawValue: key), binding: LiveBinding(pid: pid, processStart: 5_000, windowID: cg),
        fingerprint: Fingerprint(app: BundleID(rawValue: "com.example.app"), title: "a title"), display: display,
        visibility: .shown(frame: display == laptopID ? onLaptop : onAbove), isLeftAlone: false)
}

/// Two displays: windows 7 (Terminal, cg 306) and 8 (Notes, cg 41) on the
/// laptop, window 9 (Safari, cg 50) on the display above.
private func desk() -> WorkspaceState {
    var state = WorkspaceState()
    state.displays = [laptop, above]
    for window in [
        tracked(7, pid: 501, cg: 306, on: laptopID), tracked(8, pid: 502, cg: 41, on: laptopID),
        tracked(9, pid: 503, cg: 50, on: aboveID),
    ] {
        state.windows[window.key] = window
    }
    return state
}

private func entry(_ id: UInt32, pid: Int32, layer: Int = 0, _ bounds: Frame = onLaptop) -> WindowListEntry {
    WindowListEntry(windowID: id, pid: pid, layer: layer, bounds: bounds)
}

private func orders(_ entries: [WindowListEntry], _ state: WorkspaceState = desk()) -> [DisplayID: String] {
    StackingLines.orders(entries, in: state, kokoPID: kokoPID)
}

private func observation(front pid: Int32?, _ window: UInt32?) -> Observation {
    Observation(displays: [laptop, above], frontmostWindow: window, frontmostPID: pid)
}

struct StackingLinesTests {
    // MARK: Orders

    @Test func `each display lists its tracked windows and koko's own windows front to back`() {
        let border = Frame(x: 36, y: 56, width: 808, height: 508)
        let list = [
            entry(41, pid: 502),
            entry(77, pid: kokoPID, layer: 3, border),
            entry(50, pid: 503, onAbove),
            entry(306, pid: 501),
        ]
        #expect(orders(list) == [laptopID: "8 koko(layer 3) 7", aboveID: "9"])
    }

    @Test func `a window koko does not track is left out, and so is one matching only its id or only its pid`() {
        let list = [
            entry(1, pid: 600),  // the Dock or another app's untracked window
            entry(306, pid: 777),  // window 7's id under another pid
            entry(999, pid: 501),  // another window of window 7's app
            entry(306, pid: 501),
        ]
        #expect(orders(list) == [laptopID: "7", aboveID: "none"])
    }

    @Test func `a koko window goes to the display holding its centre, and one on no display is left out`() {
        let straddling = Frame(x: 100, y: -300, width: 400, height: 400)  // centre at y -100, above
        let offEveryDisplay = Frame(x: 5_000, y: 5_000, width: 100, height: 100)
        let list = [
            entry(80, pid: kokoPID, layer: 101, straddling),
            entry(81, pid: kokoPID, layer: 0, offEveryDisplay),
            entry(50, pid: 503, onAbove),
        ]
        #expect(orders(list) == [laptopID: "none", aboveID: "koko(layer 101) 9"])
    }

    @Test func `a display with no tracked or koko window has the order none`() {
        #expect(orders([]) == [laptopID: "none", aboveID: "none"])
    }

    @Test func `more than 20 entries on a display end in the count of the rest`() {
        let list = (0..<23).map { entry(UInt32(100 + $0), pid: kokoPID, layer: $0) } + [entry(306, pid: 501)]
        let twenty = (0..<20).map { "koko(layer \($0))" }.joined(separator: " ")
        #expect(orders(list)[laptopID] == "\(twenty) +4")
        // Twenty entries exactly need no count.
        #expect(orders(Array(list.prefix(20)))[laptopID] == twenty)
    }

    // MARK: Change detection

    @Test func `the same order twice writes one line, and a changed display writes only its own`() {
        var tracker = StackingLines.Tracker()
        let first = tracker.lines(for: [laptopID: "8 7", aboveID: "9"], index: 4)
        let same = tracker.lines(for: [laptopID: "8 7", aboveID: "9"], index: 5)
        let reordered = tracker.lines(for: [laptopID: "7 koko(layer 3) 8", aboveID: "9"], index: 6)
        let emptied = tracker.lines(for: [laptopID: "none", aboveID: "9"], index: 7)
        #expect(first == ["4 stacking display 37D8832A#0: 8 7", "4 stacking display 9C1F04B2#0: 9"])
        #expect(same == [])
        #expect(reordered == ["6 stacking display 37D8832A#0: 7 koko(layer 3) 8"])
        #expect(emptied == ["7 stacking display 37D8832A#0: none"])
    }

    // MARK: When to read

    /// Whether each observation in turn reads, on one tracker.
    private func reads(_ observations: [Observation], effectsAfter: Set<Int> = []) -> [Bool] {
        var tracker = StackingLines.Tracker()
        return observations.enumerated().map { index, observation in
            let reads = tracker.shouldRead(after: observation)
            if effectsAfter.contains(index) { tracker.eventHadEffects() }
            return reads
        }
    }

    @Test func `the first observation reads, and one with the same front window and no effects since does not`() {
        let same = observation(front: 501, 306)
        #expect(reads([same, same, same]) == [true, false, false])
    }

    @Test func `a change of front window or front app makes the observation read`() {
        let fronts = [
            observation(front: 501, 306), observation(front: 501, 307), observation(front: 502, 307),
            observation(front: nil, nil), observation(front: nil, nil),
        ]
        #expect(reads(fronts) == [true, true, true, true, false])
    }

    @Test func `an event with effects makes the next observation read, once`() {
        let same = observation(front: 501, 306)
        #expect(reads([same, same, same], effectsAfter: [0]) == [true, true, false])
    }
}
