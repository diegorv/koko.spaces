import KokoCore

/// The `events` lines of the window stacking: the front-to-back order of
/// koko's tracked windows and koko's own windows on each display, read
/// from the window server's on-screen list. Each line starts with the
/// observation's number without its `#`, so the e2e oracle reads it as
/// `other`. Keys, pids and layers only, nothing private.
package enum StackingLines {
    /// The entries a display's order lists before the rest are counted as `+<m>`.
    package static let cap = 20

    /// Each display's order from `entries`, front to back: a tracked window by
    /// its key on the display the state gives it, a window of `kokoPID` as
    /// `koko(layer <l>)` on the display holding its bounds' centre, every
    /// other window left out. Every display of the state has an order, `none`
    /// when nothing is on it.
    package static func orders(_ entries: [WindowListEntry], in state: WorkspaceState, kokoPID: Int32) -> [DisplayID:
        String]
    {
        var listed: [DisplayID: [String]] = Dictionary(uniqueKeysWithValues: state.displays.map { ($0.id, []) })
        for entry in entries {
            if entry.pid == kokoPID {
                let centre = entry.bounds.center
                guard let display = state.displays.first(where: { $0.frame.rect.contains(centre) }) else { continue }
                listed[display.id, default: []].append("koko(layer \(entry.layer))")
            } else if let window = state.windows.values.first(where: {
                $0.binding.pid == entry.pid && $0.binding.windowID == entry.windowID
            }) {
                listed[window.display, default: []].append("\(window.key.rawValue)")
            }
        }
        return listed.mapValues { names in
            guard !names.isEmpty else { return "none" }
            let rest = names.count > cap ? " +\(names.count - cap)" : ""
            return names.prefix(cap).joined(separator: " ") + rest
        }
    }

    /// When the Engine reads the on-screen list, and which orders it writes.
    package struct Tracker {
        /// The frontmost app and window at the last read; nil before the first.
        private var front: Front?
        /// Whether an event with effects was handled since the last read.
        private var hadEffects = false
        /// The order last written for each display.
        private var written: [DisplayID: String] = [:]

        private struct Front: Equatable {
            let pid: Int32?
            let window: UInt32?
        }

        package init() {}

        /// Whether the list is read after `observation`: the first time, when
        /// its frontmost app or window differs from the last read's, or when
        /// an event with effects came since. True counts as the read.
        package mutating func shouldRead(after observation: Observation) -> Bool {
            let now = Front(pid: observation.frontmostPID, window: observation.frontmostWindow)
            guard hadEffects || front != now else { return false }
            front = now
            hadEffects = false
            return true
        }

        /// Notes an event with effects: the next observation reads.
        package mutating func eventHadEffects() {
            hadEffects = true
        }

        /// `<index> stacking display <key>: <order>` for each display whose
        /// order differs from the last written for it, by display key.
        package mutating func lines(for orders: [DisplayID: String], index: Int) -> [String] {
            orders.sorted { $0.key.key < $1.key.key }.compactMap { display, order in
                guard written[display] != order else { return nil }
                written[display] = order
                return "\(index) stacking display \(display.key): \(order)"
            }
        }
    }
}
