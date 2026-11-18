import KokoCore

/// Random events built from every case the core handles. A new event case
/// gets a branch here, so the random sequence covers it.
struct RandomEvents {
    private var generator: SplitMix64

    /// Two UUIDs for up to three displays, so identical monitors come up.
    private let uuids = ["37D8832A-2D66-02CA-B9F7-8F30A301B230", "5E3B2C1A-0F9D-4E8B-A7C6-1D2E3F4A5B6C"]

    init(seed: UInt64) {
        generator = SplitMix64(seed: seed)
    }

    mutating func next() -> Event {
        let bootSession = BootSessionID(rawValue: Int64.random(in: 1...1_000, using: &generator))
        return .launched(persisted: nil, observation: Observation(displays: displays()), bootSession: bootSession)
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
