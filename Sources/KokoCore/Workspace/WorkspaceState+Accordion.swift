import CoreGraphics

/// One zone of a workspace shown on a display, as the accordion pass
/// compares it before and after an event.
struct AccordionLayout: Equatable {
    let display: Display
    let zone: Zone
    let padding: Double
    let stack: [WindowKey]
}

/// Which zone of which workspace an `AccordionLayout` is.
struct AccordionLayoutKey: Hashable {
    let workspace: WorkspaceID
    let zone: ZoneID
}

extension WorkspaceState {
    /// The windows stacked in `zone` of `workspace`, in the order their edges
    /// show: the windows of the members placed there for the current display
    /// configuration, tracked and not left alone, in ascending window key, the
    /// fixed order ⌃⌥⌘C cycles in. Shown or parked does not matter, so the
    /// count holds while `assertDesk` restores a workspace one window at a
    /// time. A missing app takes no place. This is the one place that decides
    /// the order.
    func accordionStack(of zone: ZoneID, in workspace: Workspace) -> [WindowKey] {
        guard let placements = workspace.arrangements[currentConfiguration]?.placements else { return [] }
        return workspace.members.values.compactMap { member -> WindowKey? in
            guard case .zone(zone, _)? = placements[member.id], let key = member.window, let window = windows[key],
                !window.isLeftAlone
            else { return nil }
            return key
        }
        .sorted { $0.rawValue < $1.rawValue }
    }

    /// The frame of the window `key` placed in `zone` of `workspace`, shown on
    /// `display`: the zone's frame in that display's visible frame, and for an
    /// accordion zone holding `key`, its place among the stack's edges
    /// (`ZoneGeometry.accordionFrame`). Every way of putting a window in a
    /// zone goes through here.
    func zoneFrame(of key: WindowKey, in zone: Zone, of workspace: Workspace, on display: Display) -> Frame {
        let frame = ZoneGeometry.frame(for: zone.rect.fraction, in: display.visibleFrame.rect)
        guard let direction = zone.accordion else { return Frame(frame) }
        let stack = accordionStack(of: zone.id, in: workspace)
        guard let index = stack.firstIndex(of: key) else { return Frame(frame) }
        return Frame(
            ZoneGeometry.accordionFrame(
                in: frame, index: index, count: stack.count, direction: direction, padding: accordionPadding))
    }

    /// Every zone of the layout of every workspace shown on a display, with
    /// what lays its windows out: the display, the zone's rect and mark, the
    /// padding and the stack.
    func accordionLayouts() -> [AccordionLayoutKey: AccordionLayout] {
        var layouts: [AccordionLayoutKey: AccordionLayout] = [:]
        for display in displays {
            guard let workspace = shownWorkspace(on: display.id),
                let zones = workspace.arrangements[currentConfiguration]?.zoneLayout?.zones
            else { continue }
            for zone in zones {
                layouts[AccordionLayoutKey(workspace: workspace.id, zone: zone.id)] = AccordionLayout(
                    display: display, zone: zone, padding: accordionPadding,
                    stack: accordionStack(of: zone.id, in: workspace))
            }
        }
        return layouts
    }

    /// The accordion pass `handle` runs after every event: each zone whose
    /// layout differs from `before` (or is new) and is an accordion zone now
    /// or was one before has every window of its stack that is shown and not
    /// left alone restored to its `zoneFrame`, in window-key order. A window
    /// `effects` already restores keeps that restore, and the window a drag
    /// holds is left to its drop (story 55). The restores go before the first
    /// effect that is not a restore, so restores still come first. Comparing
    /// stacks rather than frames means a frame macOS clamped never starts a
    /// loop. While a desk re-assert is pending nothing is added: the
    /// re-assert puts every window in place.
    ///
    /// A window whose key is in `admitted` (minted by this event) was seated
    /// before the windows admitted after it joined the stack, so its own
    /// restore may carry the frame of a smaller stack. When its last restore
    /// or park in `effects` is a restore to a shown, changed accordion stack,
    /// that restore keeps its place and takes the window's `zoneFrame` in the
    /// completed stack. A later park, an earlier move and the held window
    /// stay as they are.
    mutating func relayoutAccordions(
        since before: [AccordionLayoutKey: AccordionLayout], effects: [Effect], admitted: Range<Int>
    ) -> [Effect] {
        guard !isDeskReassertPending else { return effects }
        let after = accordionLayouts()
        var combined = effects
        if !admitted.isEmpty {
            for (key, layout) in after where layout != before[key] && layout.zone.accordion != nil {
                guard let workspace = workspaces.first(where: { $0.id == key.workspace }) else { continue }
                for window in layout.stack where admitted.contains(window.rawValue) && window != drag.grab?.window {
                    guard let tracked = windows[window], case .shown = tracked.visibility,
                        let index = combined.lastIndex(where: { effect in
                            switch effect {
                            case .restore(window, _, _), .park(window, _, _): true
                            default: false
                            }
                        }),
                        case .restore(_, let binding, let frame) = combined[index], binding == tracked.binding
                    else { continue }
                    let target = zoneFrame(of: window, in: layout.zone, of: workspace, on: layout.display)
                    guard target != frame else { continue }
                    combined[index] = .restore(window: window, binding: binding, frame: target)
                    windows[window]?.visibility = .shown(frame: target)
                }
            }
        }
        var restored = Set(
            effects.compactMap { effect -> WindowKey? in
                if case .restore(let window, _, _) = effect { window } else { nil }
            })
        if let held = drag.grab?.window { restored.insert(held) }
        var targets: [WindowKey: Frame] = [:]
        for (key, layout) in after where layout != before[key] {
            guard layout.zone.accordion != nil || before[key]?.zone.accordion != nil,
                let workspace = workspaces.first(where: { $0.id == key.workspace })
            else { continue }
            for window in layout.stack where !restored.contains(window) {
                guard case .shown = windows[window]?.visibility else { continue }
                targets[window] = zoneFrame(of: window, in: layout.zone, of: workspace, on: layout.display)
            }
        }
        var restores: [Effect] = []
        for key in targets.keys.sorted(by: { $0.rawValue < $1.rawValue }) {
            guard let window = windows[key], let frame = targets[key] else { continue }
            windows[key]?.visibility = .shown(frame: frame)
            restores.append(.restore(window: key, binding: window.binding, frame: frame))
        }
        guard !restores.isEmpty else { return combined }
        let index =
            combined.firstIndex { effect in
                if case .restore = effect { false } else { true }
            } ?? combined.endIndex
        combined.insert(contentsOf: restores, at: index)
        return combined
    }

    /// The `setAccordion` rule: in build mode, on the build display only, the
    /// zone `zone` of the layout of the workspace shown there is marked
    /// accordion in `direction`, or unmarked with nil. The accordion pass then
    /// lays its windows out, or back to the full zone. Any other display,
    /// outside build mode, a zone not in that layout or the same value
    /// changes nothing.
    mutating func setAccordion(_ direction: AccordionDirection?, zone: ZoneID, on display: DisplayID) -> [Effect] {
        guard desk.view == .building, display == desk.buildDisplay,
            let workspace = workspaces.firstIndex(where: { $0.id == desk.shown[display] }),
            let index = workspaces[workspace].arrangements[currentConfiguration]?.zoneLayout?.zones.firstIndex(
                where: { $0.id == zone })
        else { return [] }
        workspaces[workspace].arrangements[currentConfiguration]?.zoneLayout?.zones[index].accordion = direction
        return []
    }

    /// The `setAccordionPadding` rule: a valid padding (`AccordionPadding`)
    /// becomes the one accordion frames use, and the accordion pass lays out
    /// every shown accordion stack again; any other value changes nothing.
    /// The one rule besides `launched` that counts before the first launch,
    /// so the launch already lays out with it.
    mutating func setAccordionPadding(_ points: Double) -> [Effect] {
        guard AccordionPadding.isValid(points) else { return [] }
        accordionPadding = points
        return []
    }
}
