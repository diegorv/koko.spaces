import CoreGraphics
import KokoCore

/// Random events built from every case the core handles. A new event case
/// gets a branch here, so the random sequence covers it.
struct RandomEvents {
    private var generator: SplitMix64
    /// CoreGraphics window ids are handed out once, as macOS does.
    private var nextWindowID: UInt32 = 1

    /// Two UUIDs for up to three displays, so identical monitors come up.
    private let uuids = ["37D8832A-2D66-02CA-B9F7-8F30A301B230", "5E3B2C1A-0F9D-4E8B-A7C6-1D2E3F4A5B6C"]
    private let subroles: [String?] = [
        "AXStandardWindow", "AXStandardWindow", "AXStandardWindow", "AXDialog", "AXFloatingWindow", "AXUnknown", nil,
    ]

    init(seed: UInt64) {
        generator = SplitMix64(seed: seed)
    }

    mutating func next() -> Event {
        let bootSession = BootSessionID(rawValue: Int64.random(in: 1...1_000, using: &generator))
        return .launched(persisted: nil, observation: observation(), bootSession: bootSession)
    }

    private mutating func chance(_ probability: Double) -> Bool {
        Double.random(in: 0..<1, using: &generator) < probability
    }

    /// The displays and a random window table: up to six apps of every policy,
    /// some not answering, with windows of every kind anywhere on or off the displays.
    private mutating func observation() -> Observation {
        let displays = displays()
        let extent = displays.map(\.frame.rect).reduce(CGRect.null) { $0.union($1) }
        var apps: [ObservedApp] = []
        var windowList: [WindowListEntry] = []
        for index in 0..<Int.random(in: 0...6, using: &generator) {
            let pid = Int32(500 + index)
            var candidates: [WindowCandidate] = []
            for _ in 0..<Int.random(in: 0...5, using: &generator) {
                let candidate = window(in: extent)
                candidates.append(candidate)
                windowList.append(
                    WindowListEntry(
                        windowID: candidate.windowID, pid: pid, layer: candidate.layer, bounds: candidate.frame))
            }
            let policy: ActivationPolicy = chance(0.8) ? .regular : chance(0.5) ? .accessory : .prohibited
            apps.append(
                ObservedApp(
                    bundleID: BundleID(rawValue: "app.\(index)"), pid: pid, processStart: Double(pid),
                    activationPolicy: policy, isKoko: chance(0.05),
                    answer: chance(0.1) ? .notAnswering : .answered(candidates)))
        }
        return Observation(
            displays: displays, windowList: windowList, apps: apps, runningPIDs: Set(apps.map(\.pid)),
            frontmostWindow: windowList.randomElement(using: &generator)?.windowID,
            isSessionLocked: chance(0.05), isLeftMouseDown: chance(0.1),
            time: .milliseconds(Int.random(in: 0...86_400_000, using: &generator)))
    }

    /// A window whose frame lies anywhere within 500 points of the displays,
    /// so some sit across a display edge or on no display at all.
    private mutating func window(in extent: CGRect) -> WindowCandidate {
        let width = Double(Int.random(in: 20...2_000, using: &generator))
        let height = Double(Int.random(in: 20...1_400, using: &generator))
        let x = Double(Int.random(in: Int(extent.minX) - 500...Int(extent.maxX) + 500, using: &generator))
        let y = Double(Int.random(in: Int(extent.minY) - 500...Int(extent.maxY) + 500, using: &generator))
        var windowID: UInt32 = 0
        if !chance(0.05) {
            windowID = nextWindowID
            nextWindowID += 1
        }
        return WindowCandidate(
            role: chance(0.95) ? "AXWindow" : "AXSheet",
            subrole: subroles[Int.random(in: 0..<subroles.count, using: &generator)], windowID: windowID,
            layer: chance(0.85) ? 0 : [3, 8, 25, -1][Int.random(in: 0..<4, using: &generator)],
            frame: Frame(x: x, y: y, width: width, height: height), isPositionSettable: chance(0.95),
            isMinimized: chance(0.1), isAppHidden: chance(0.1), isFullscreen: chance(0.05),
            title: chance(0.2) ? nil : "Window \(windowID)")
    }

    /// One to three displays side by side, one of them the main display, which
    /// sits at the origin as in the global coordinate space (SW-41).
    private mutating func displays() -> [Display] {
        let count = Int.random(in: 1...3, using: &generator)
        let main = Int.random(in: 0..<count, using: &generator)
        var x = 0.0
        var reported: [(uuid: String, frame: Frame)] = []
        for _ in 0..<count {
            let width = Double(Int.random(in: 1_024...3_840, using: &generator))
            let height = Double(Int.random(in: 768...2_160, using: &generator))
            let uuid = uuids[Int.random(in: 0..<uuids.count, using: &generator)]
            reported.append((uuid: uuid, frame: Frame(x: x, y: 0, width: width, height: height)))
            x += width
        }
        let mainX = reported[main].frame.x
        for index in reported.indices {
            reported[index].frame.x -= mainX
        }
        return zip(DisplayID.identify(reported), reported).enumerated().map { offset, display in
            let (id, reported) = display
            var visible = reported.frame
            visible.y += 33
            visible.height -= 33
            return Display(id: id, frame: reported.frame, visibleFrame: visible, isMain: offset == main)
        }
    }
}
