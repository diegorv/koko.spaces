import KokoCore

/// The `events` lines that say what an event changed in the state, read from
/// the state before and after it: each starts with the event's number, as its
/// `processed` line does, without its `#`, so the e2e oracle reads it as
/// `other`. Ids, keys, pids and indexes are public; a bundle id, a workspace,
/// variant or profile name, a slot and the combination go in the private part.
package enum EventChangeLines {
    package struct Line: Equatable, Sendable {
        package var text: String
        package var privatePart: String?

        package init(_ text: String, private privatePart: String? = nil) {
            self.text = text
            self.privatePart = privatePart
        }
    }

    /// The lines of the `index`th event, `event`, which turned `before` into
    /// `after`. The launch starts from the unlaunched state: it writes its
    /// launch line first (`launchLine`), no workspace or saved arrangement
    /// line (the `state.json loaded` line counts them), no zone line and no
    /// display change line. A launch that resumed the persisted state reads
    /// its window, place and returning lines from that state instead, so a
    /// re-matched window writes no join; a fresh one writes none of them.
    /// `gate` is the core's gate of an observation, nil for any other event:
    /// the display change and shown lines are written when it says
    /// `ObservationGate.isDisplayChange` and the state's displays changed, so
    /// an ignored observation or displays the core refused write none.
    package static func lines(
        before: WorkspaceState, after: WorkspaceState, event: Event, index: Int, gate: ObservationGate?
    ) -> [Line] {
        let isLaunch = if case .launched = event { true } else { false }
        let resumed: WorkspaceState? =
            if case .launched(let persisted?, _, _, _) = event, persisted.isResumable { persisted } else { nil }
        let displaysChanged = gate?.isDisplayChange == true && before.displays != after.displays
        var lines: [Line] = []
        if case .launched(let persisted, let observation, let bootSession, _) = event {
            lines.append(launchLine(persisted, observation, bootSession, after: after))
        }
        if !isLaunch {
            lines += windowLines(before, after)
            lines += zoneLines(before, after)
        } else if let resumed {
            lines += windowLines(resumed, after)
        }
        lines += numberLines(before, after)
        if before.focusedDisplay != after.focusedDisplay {
            lines.append(
                Line(
                    "focus display \(describe(before.focusedDisplay)) -> \(describe(after.focusedDisplay))"
                        + " by \(EventLogLine.caseName(event))"))
        }
        lines += placeLines(resumed ?? before, after)
        lines += burstLines(before, after)
        if !isLaunch {
            if displaysChanged { lines.append(displayChangeLine(before, after)) }
            lines += returningLines(before, after)
            if displaysChanged { lines += shownLines(before, after) }
        } else if let resumed {
            lines += returningLines(resumed, after)
        }
        if before.isDeskReassertPending != after.isDeskReassertPending {
            lines.append(Line(after.isDeskReassertPending ? "desk reassert pending" : "desk reassert done"))
        }
        if before.activeProfile != after.activeProfile {
            func index(_ state: WorkspaceState) -> String {
                state.displayProfiles.firstIndex { $0.name == state.activeProfile }.map(String.init) ?? "none"
            }
            lines.append(
                Line(
                    "profile \(index(before)) -> \(index(after))",
                    private: "\(before.activeProfile ?? "none") -> \(after.activeProfile ?? "none")"))
        }
        if !isLaunch { lines += workspaceLines(before, after) }
        lines += variantLines(before, after)
        if !isLaunch { lines += arrangementLines(before, after) }
        lines += profileListLines(before, after)
        if before.desk.view != after.desk.view {
            lines.append(Line("view \(before.desk.view.rawValue) -> \(after.desk.view.rawValue)"))
        }
        if before.desk.buildDisplay != after.desk.buildDisplay {
            lines.append(
                Line("build display \(describe(before.desk.buildDisplay)) -> \(describe(after.desk.buildDisplay))"))
        }
        return lines.map { Line("\(index) \($0.text)", private: $0.privatePart) }
    }

    /// Whether the launch resumed `persisted` (`WorkspaceState.isResumable`)
    /// or started fresh with no state or a damaged one; the boot session,
    /// `unknown` with no state or when either id is 0; whether the run that
    /// wrote the state quit or crashed (its `cleanShutdown`), left out with
    /// no state; the display counts; and what became of each persisted
    /// window: re-matched, left a place (filled in the launch or not), or
    /// forgotten, every one on a fresh launch. A launch observation that was
    /// locked or read no display is named at the end, a fact of it: a fresh
    /// launch adopts its displays all the same.
    private static func launchLine(
        _ persisted: WorkspaceState?, _ observation: Observation, _ bootSession: BootSessionID,
        after: WorkspaceState
    ) -> Line {
        let kind =
            if let persisted { persisted.isResumable ? "resumed" : "fresh: damaged" } else { "fresh: no state" }
        let boot =
            if let saved = persisted?.bootSession, saved.rawValue != 0, bootSession.rawValue != 0 {
                saved == bootSession ? "same" : "other"
            } else { "unknown" }
        let previousRun = persisted.map { " previous run \($0.cleanShutdown ? "quit" : "crashed")" } ?? ""
        var rematched = 0
        var places = 0
        var forgotten = 0
        if let persisted, persisted.isResumable {
            let was = memberships(persisted)
            for key in persisted.windows.keys {
                guard after.windows[key] == nil else {
                    rematched += 1
                    continue
                }
                if case .forgotten = fate(of: key, was: was, after: after) { forgotten += 1 } else { places += 1 }
            }
        } else {
            forgotten = persisted?.windows.count ?? 0
        }
        let ignored =
            if observation.isSessionLocked { " observation locked" } else if observation.displays.isEmpty {
                " observation no displays"
            } else { "" }
        return Line(
            "launch \(kind) boot \(boot)\(previousRun) displays \(persisted?.displays.count ?? 0)"
                + " -> \(after.displays.count) windows rematched \(rematched) places \(places) forgotten \(forgotten)"
                + ignored)
    }

    /// Each workspace made, deleted, or kept under another name.
    private static func workspaceLines(_ before: WorkspaceState, _ after: WorkspaceState) -> [Line] {
        var lines: [Line] = []
        for workspace in after.workspaces {
            if let old = before.workspaces.first(where: { $0.id == workspace.id }) {
                if old.name != workspace.name {
                    lines.append(
                        Line("workspace \(workspace.id.rawValue) renamed", private: "\(old.name) -> \(workspace.name)"))
                }
            } else {
                lines.append(Line("workspace \(workspace.id.rawValue) created", private: workspace.name))
            }
        }
        for workspace in before.workspaces where !after.workspaces.contains(where: { $0.id == workspace.id }) {
            lines.append(Line("workspace \(workspace.id.rawValue) deleted", private: workspace.name))
        }
        return lines
    }

    /// Each workspace kept whose variant count, active variant or variant
    /// names changed; a change inside a variant's arrangements is not one.
    private static func variantLines(_ before: WorkspaceState, _ after: WorkspaceState) -> [Line] {
        after.workspaces.compactMap { workspace in
            guard let old = before.workspaces.first(where: { $0.id == workspace.id }) else { return nil }
            let was = old.variants.map(\.name)
            let now = workspace.variants.map(\.name)
            guard was != now || old.activeVariant != workspace.activeVariant else { return nil }
            return Line(
                "variants ws \(workspace.id.rawValue) \(was.count) active \(old.activeVariant)"
                    + " -> \(now.count) active \(workspace.activeVariant)",
                private: "\(was.joined(separator: ", ")) -> \(now.joined(separator: ", "))")
        }
    }

    /// Each saved arrangement that appeared, changed or went, by profile
    /// name: in each profile the removed ones first, then those saved or
    /// replaced, so a slot rename that re-keys them reads as both. The
    /// profile's index is read after the event, before it for a removal.
    private static func arrangementLines(_ before: WorkspaceState, _ after: WorkspaceState) -> [Line] {
        guard before.savedArrangements != after.savedArrangements else { return [] }
        func line(
            _ kind: String, _ profile: String, _ combination: String, _ saved: SavedArrangement,
            in state: WorkspaceState
        ) -> Line {
            let index = state.displayProfiles.firstIndex { $0.name == profile }.map(String.init) ?? "none"
            return Line(
                "arrangement \(kind) profile \(index) workspaces \(saved.workspaces.count)",
                private: "\(profile): \(combination)")
        }
        var lines: [Line] = []
        for profile in Set(before.savedArrangements.keys).union(after.savedArrangements.keys).sorted() {
            let was = before.savedArrangements[profile] ?? [:]
            let now = after.savedArrangements[profile] ?? [:]
            for (combination, saved) in was.sorted(by: { $0.key < $1.key }) where now[combination] == nil {
                lines.append(line("removed", profile, combination, saved, in: before))
            }
            for (combination, saved) in now.sorted(by: { $0.key < $1.key }) where was[combination] != saved {
                let kind = was[combination] == nil ? "saved" : "replaced"
                lines.append(line(kind, profile, combination, saved, in: after))
            }
        }
        return lines
    }

    /// The profile list's count before and after, and how many profiles
    /// were added, removed, or kept by name with other rules or preferences.
    private static func profileListLines(_ before: WorkspaceState, _ after: WorkspaceState) -> [Line] {
        let was = before.displayProfiles
        let now = after.displayProfiles
        guard was != now else { return [] }
        let added = now.filter { profile in !was.contains { $0.name == profile.name } }.map(\.name)
        let removed = was.filter { profile in !now.contains { $0.name == profile.name } }.map(\.name)
        let changed = now.filter { profile in was.contains { $0.name == profile.name && $0 != profile } }.map(\.name)
        func names(_ group: [String]) -> String { group.isEmpty ? "none" : group.joined(separator: ", ") }
        return [
            Line(
                "profiles \(was.count) -> \(now.count): added \(added.count) removed \(removed.count)"
                    + " changed \(changed.count)",
                private: "added \(names(added)); removed \(names(removed)); changed \(names(changed))")
        ]
    }

    /// The workspace and member each tracked window is a member of, the
    /// first workspace's when several share it.
    private static func memberships(_ state: WorkspaceState) -> [WindowKey: (workspace: WorkspaceID, member: MemberID)]
    {
        var memberships: [WindowKey: (workspace: WorkspaceID, member: MemberID)] = [:]
        for workspace in state.workspaces {
            for member in workspace.members.values.sorted(by: { $0.id.rawValue < $1.id.rawValue })
            where memberships[member.window] == nil {
                memberships[member.window] = (workspace.id, member.id)
            }
        }
        return memberships
    }

    /// Joined, gone, a new CoreGraphics id under the same key (a native-tab
    /// swap), moved to another workspace, left alone and back. A gone
    /// window's place can be filled in the same event (a give-back that
    /// another window moves into), so no place is left after the event: the
    /// window that holds its member then is named instead.
    private static func windowLines(_ before: WorkspaceState, _ after: WorkspaceState) -> [Line] {
        let was = memberships(before)
        let now = memberships(after)
        var lines: [Line] = []
        for key in after.windows.keys.sorted(by: { $0.rawValue < $1.rawValue }) where before.windows[key] == nil {
            guard let window = after.windows[key] else { continue }
            let membership = now[key]
            lines.append(
                Line(
                    "window \(key.rawValue) joined ws \(describe(membership?.workspace))"
                        + " member \(membership.map { String($0.member.rawValue) } ?? "none")"
                        + " display \(window.display.key) pid \(window.binding.pid) cg \(window.binding.windowID)",
                    private: window.fingerprint.app.rawValue))
        }
        for key in before.windows.keys.sorted(by: { $0.rawValue < $1.rawValue }) where after.windows[key] == nil {
            switch fate(of: key, was: was, after: after) {
            case .place(let place):
                let kind = place.isProvisional ? "provisional" : "waiting"
                lines.append(
                    Line(
                        "window \(key.rawValue) gone -> place \(place.member.rawValue)"
                            + " ws \(place.workspace.rawValue) \(kind)"))
            case .filled(let filler, let workspace):
                lines.append(
                    Line("window \(key.rawValue) gone -> filled by window \(filler.rawValue) ws \(workspace.rawValue)"))
            case .forgotten:
                lines.append(Line("window \(key.rawValue) gone -> forgotten"))
            }
        }
        for key in before.windows.keys.sorted(by: { $0.rawValue < $1.rawValue }) {
            guard let old = before.windows[key], let new = after.windows[key] else { continue }
            if old.binding.windowID != new.binding.windowID {
                lines.append(Line("window \(key.rawValue) cg \(old.binding.windowID) -> \(new.binding.windowID)"))
            }
            if let from = was[key]?.workspace, let to = now[key]?.workspace, from != to {
                lines.append(Line("window \(key.rawValue) ws \(from.rawValue) -> \(to.rawValue)"))
            }
            if old.isLeftAlone != new.isLeftAlone {
                lines.append(Line("window \(key.rawValue) \(new.isLeftAlone ? "left alone" : "back")"))
            }
        }
        return lines
    }

    /// What became of a window gone after the event.
    private enum Fate {
        /// It left this place, still there after the event.
        case place(WaitingPlace)
        /// Another window holds its member in its workspace after the event.
        case filled(by: WindowKey, workspace: WorkspaceID)
        case forgotten
    }

    /// The fate of `key`, a window `was` (the memberships before the event)
    /// holds and `after` no longer tracks: a place left after the event wins
    /// over a filler, as they cannot both hold the member.
    private static func fate(
        of key: WindowKey, was: [WindowKey: (workspace: WorkspaceID, member: MemberID)], after: WorkspaceState
    ) -> Fate {
        guard let (workspace, member) = was[key] else { return .forgotten }
        if let place = after.waitingPlaces.first(where: { $0.member == member }) { return .place(place) }
        if let filler = after.workspaces.first(where: { $0.id == workspace })?.members[member]?.window, filler != key {
            return .filled(by: filler, workspace: workspace)
        }
        return .forgotten
    }

    /// Each member kept in its workspace whose placement for the current
    /// configuration changed kind or zone; a free window's new frame is no
    /// change. A display change remaps every placement, so its own lines
    /// say what happened instead.
    private static func zoneLines(_ before: WorkspaceState, _ after: WorkspaceState) -> [Line] {
        let configuration = after.currentConfiguration
        guard before.currentConfiguration == configuration else { return [] }
        func describe(_ placement: Placement) -> String {
            switch placement {
            case .zone(let id, _): String(id.rawValue)
            case .free: "free"
            }
        }
        var lines: [Line] = []
        for workspace in after.workspaces {
            guard let old = before.workspaces.first(where: { $0.id == workspace.id }) else { continue }
            for member in workspace.members.values.sorted(by: { $0.id.rawValue < $1.id.rawValue }) {
                guard old.members[member.id] != nil,
                    let from = old.arrangements[configuration]?.placements[member.id].map(describe),
                    let to = workspace.arrangements[configuration]?.placements[member.id].map(describe), from != to
                else { continue }
                lines.append(
                    Line("window \(member.window.rawValue) ws \(workspace.id.rawValue) zone \(from) -> \(to)"))
            }
        }
        return lines
    }

    /// Workspace numbers, app rules and preferred displays.
    private static func numberLines(_ before: WorkspaceState, _ after: WorkspaceState) -> [Line] {
        var lines: [Line] = []
        for workspace in after.workspaces {
            guard let old = before.workspaces.first(where: { $0.id == workspace.id }), old.number != workspace.number
            else { continue }
            lines.append(
                Line(
                    "ws \(workspace.id.rawValue) number \(describe(old.number)) -> \(describe(workspace.number))",
                    private: workspace.name))
        }
        if before.appRules != after.appRules {
            func numbers(_ rules: [AppRule]) -> String {
                rules.isEmpty ? "none" : rules.map { String($0.workspace) }.joined(separator: ",")
            }
            func apps(_ rules: [AppRule]) -> String {
                rules.isEmpty
                    ? "none"
                    : rules.map { "\($0.app.rawValue):\($0.workspace)\($0.switch ? " switch" : "")" }
                        .joined(separator: ", ")
            }
            lines.append(
                Line(
                    "app rules \(numbers(before.appRules)) -> \(numbers(after.appRules))",
                    private: "\(apps(before.appRules)) -> \(apps(after.appRules))"))
        }
        if before.preferredSlots != after.preferredSlots {
            func slots(_ preferred: [Int: String]) -> String {
                preferred.isEmpty
                    ? "none"
                    : preferred.sorted { $0.key < $1.key }.map { "\($0.key):\($0.value)" }.joined(separator: ", ")
            }
            lines.append(
                Line(
                    "preferred displays changed",
                    private: "\(slots(before.preferredSlots)) -> \(slots(after.preferredSlots))"))
        }
        return lines
    }

    /// Places settled, filled, or ended with no window in it: dropped with
    /// its workspace, dropped when provisional (its app kept running, so the
    /// window was closed), expired when waiting. A place's start is the
    /// `gone` line of the window that left it.
    private static func placeLines(_ before: WorkspaceState, _ after: WorkspaceState) -> [Line] {
        let now = memberships(after)
        let fillers = Dictionary(now.map { ($1.member, ($0, $1.workspace)) }, uniquingKeysWith: { first, _ in first })
        var lines: [Line] = []
        for place in before.waitingPlaces.sorted(by: { $0.member.rawValue < $1.member.rawValue }) {
            let member = place.member.rawValue
            if let kept = after.waitingPlaces.first(where: { $0.member == place.member }) {
                if place.isProvisional, !kept.isProvisional {
                    lines.append(Line("place \(member) settled ws \(kept.workspace.rawValue)"))
                }
            } else if let (window, workspace) = fillers[place.member] {
                lines.append(Line("place \(member) filled by window \(window.rawValue) ws \(workspace.rawValue)"))
            } else if !after.workspaces.contains(where: { $0.id == place.workspace }) {
                lines.append(Line("place \(member) dropped ws \(place.workspace.rawValue): workspace gone"))
            } else if place.isProvisional {
                lines.append(Line("place \(member) dropped ws \(place.workspace.rawValue): window closed"))
            } else {
                lines.append(Line("place \(member) expired ws \(place.workspace.rawValue)"))
            }
        }
        return lines
    }

    /// A process's burst started, the process got none, or its burst was
    /// forgotten with its process.
    private static func burstLines(_ before: WorkspaceState, _ after: WorkspaceState) -> [Line] {
        func pids(_ keys: some Sequence<RestoreBursts.Key>) -> [Int32] { keys.map(\.pid).sorted() }
        let was = Set(before.restoreBursts.startedAt.keys)
        let now = Set(after.restoreBursts.startedAt.keys)
        return pids(now.subtracting(was)).map { Line("burst pid \($0) started") }
            + pids(after.restoreBursts.none.subtracting(before.restoreBursts.none)).map {
                Line("burst pid \($0) excluded")
            }
            + pids(was.subtracting(now)).map { Line("burst pid \($0) closed") }
    }

    /// The displays and configuration before and after, and each workspace
    /// whose active variant reused an arrangement it held for the new
    /// configuration or seeded one from the outgoing configuration's.
    private static func displayChangeLine(_ before: WorkspaceState, _ after: WorkspaceState) -> Line {
        let outgoing = before.currentConfiguration
        let configuration = after.currentConfiguration
        var reused: [WorkspaceID] = []
        var seeded: [WorkspaceID] = []
        for workspace in after.workspaces where workspace.arrangements[configuration] != nil {
            guard let old = before.workspaces.first(where: { $0.id == workspace.id }) else { continue }
            if old.arrangements[configuration] != nil {
                reused.append(workspace.id)
            } else if old.arrangements[outgoing] != nil {
                seeded.append(workspace.id)
            }
        }
        func ids(_ workspaces: [WorkspaceID]) -> String {
            workspaces.isEmpty ? "none" : workspaces.map { String($0.rawValue) }.joined(separator: ",")
        }
        func configurationText(_ id: DisplayConfigurationID) -> String { id.rawValue.isEmpty ? "none" : id.rawValue }
        return Line(
            "display change: displays \(before.displays.count) -> \(after.displays.count)"
                + " configuration \(configurationText(outgoing)) -> \(configurationText(configuration))"
                + " arrangement reused ws \(ids(reused)) seeded ws \(ids(seeded))",
            private: "\(before.combination) -> \(after.combination)")
    }

    /// Each display gone whose workspace became returning, and the display
    /// that holds it when one took it.
    private static func returningLines(_ before: WorkspaceState, _ after: WorkspaceState) -> [Line] {
        after.desk.returning.sorted { $0.key.key < $1.key.key }.compactMap { display, workspace in
            guard before.desk.returning[display] != workspace else { return nil }
            let holder = after.desk.held.sorted { $0.key.key < $1.key.key }.first { $0.value == workspace }?.key
            return Line(
                "display gone \(display.key): ws \(workspace.rawValue) returning"
                    + (holder.map { " held by display \($0.key)" } ?? ""))
        }
    }

    /// Each display that shows another workspace after a change of the
    /// displays (`ObservationGate.isDisplayChange`, as for the display change
    /// line), and where that workspace came from. `hidden` covers a
    /// preferred slot, an empty filler and a saved arrangement, which the
    /// states cannot tell apart.
    private static func shownLines(_ before: WorkspaceState, _ after: WorkspaceState) -> [Line] {
        let connected = Set(after.displays.map(\.id))
        let gone = before.displays.map(\.id).filter { !connected.contains($0) }
        return after.desk.shown.sorted { $0.key.key < $1.key.key }.compactMap { display, workspace in
            guard before.desk.shown[display] != workspace else { return nil }
            let via: String
            if before.desk.returning[display] == workspace {
                via = "returning"
            } else if before.desk.previous[display] == workspace {
                via = "previous"
            } else if let from = gone.first(where: { before.desk.shown[$0] == workspace }) {
                via = "held from \(from.key)"
            } else if !before.workspaces.contains(where: { $0.id == workspace }) {
                via = "new"
            } else {
                via = "hidden"
            }
            return Line("display \(display.key) shows ws \(workspace.rawValue) via \(via)")
        }
    }

    private static func describe(_ display: DisplayID?) -> String { display?.key ?? "none" }
    private static func describe(_ workspace: WorkspaceID?) -> String {
        workspace.map { String($0.rawValue) } ?? "none"
    }
    private static func describe(_ number: Int?) -> String { number.map(String.init) ?? "none" }

    /// What the Engine remembers of the observations so far, so that a
    /// stretch of them writes a line on entering and one on leaving, not one
    /// per observation: why they are ignored or deferred, and which apps do
    /// not answer.
    package struct Transitions: Equatable, Sendable {
        private var ignored: String?
        private var deferred: String?
        private var notAnswering: Set<Int32> = []

        package init() {}

        /// The lines of the `index`th event, `observation`, whose gate the
        /// core read is `gate` (`WorkspaceState.observationGate(for:)`, asked
        /// of the state before it), with `hasMainDisplay` whether the state
        /// after has one. The ignored, unsettled and button reasons are the
        /// gate's; `no main display` is the value `decide`'s own guard stops
        /// on. An ignored observation reads no deferral and no app.
        package mutating func lines(
            for observation: Observation, gate: ObservationGate, hasMainDisplay: Bool, index: Int
        ) -> [Line] {
            var lines: [Line] = []
            let ignoredNow: String? = gate.ignored?.rawValue ?? (hasMainDisplay ? nil : "no main display")
            if ignoredNow != ignored {
                lines.append(Line(ignoredNow.map { "observation ignored: \($0)" } ?? "observation handled again"))
                ignored = ignoredNow
            }
            if ignoredNow == nil {
                let deferredNow: String? = gate.waitsForButtonUp ? "mouse down" : gate.unsettled?.rawValue
                if deferredNow != deferred {
                    lines.append(
                        Line(deferredNow.map { "observation deferred: \($0)" } ?? "observation no longer deferred"))
                    deferred = deferredNow
                }
                for app in observation.apps.sorted(by: { $0.pid < $1.pid }) {
                    let answers = if case .answered = app.answer { true } else { false }
                    guard answers == notAnswering.contains(app.pid) else { continue }
                    if answers { notAnswering.remove(app.pid) } else { notAnswering.insert(app.pid) }
                    lines.append(
                        Line(
                            "app pid \(app.pid) \(answers ? "answering again" : "not answering")",
                            private: app.bundleID.rawValue))
                }
                notAnswering.formIntersection(observation.apps.map(\.pid))
            }
            return lines.map { Line("\(index) \($0.text)", private: $0.privatePart) }
        }
    }
}
