extension WorkspaceState {
    /// The core's one entry point (SW-13): applies an event and returns the
    /// effects the Engine must carry out. Pure and deterministic (SW-43).
    package mutating func handle(_ event: Event) -> [Effect] {
        switch event {
        case .launched(persisted: _, let observation, let bootSession):
            // The runtime state is not read yet, so every launch is a first launch.
            return firstLaunch(observation: observation, bootSession: bootSession)
        }
    }

    /// Workspace 1, active in the normal view, with a copy of the default
    /// template on the main display (OQ-6). Every managed window whose centre
    /// is on the main display (invariant 8) becomes a tracked, shown member
    /// with a free placement at its observed frame, and nothing moves.
    private mutating func firstLaunch(observation: Observation, bootSession: BootSessionID) -> [Effect] {
        self = WorkspaceState()
        self.bootSession = bootSession
        displays = observation.displays.filter(\.isMain) + observation.displays.filter { !$0.isMain }

        var zoneLayouts: [DisplayID: ZoneLayout] = [:]
        var members: [MemberID: Member] = [:]
        var placements: [MemberID: Placement] = [:]
        if let main = mainDisplay {
            if let template = BuiltInTemplates.all.first(where: { $0.name == BuiltInTemplates.defaultName }) {
                zoneLayouts[main.id] = ZoneLayout(copying: template, ids: &nextIDs)
            }
            for app in observation.apps {
                guard case .answered(let candidates) = app.answer else { continue }
                for candidate in candidates
                where eligibility.isManaged(candidate, of: app, at: observation.time)
                    && main.frame.rect.contains(candidate.frame.center)
                {
                    let key = nextIDs.mintWindowKey()
                    windows[key] = TrackedWindow(
                        key: key,
                        binding: LiveBinding(
                            pid: app.pid, processStart: app.processStart, windowID: candidate.windowID),
                        fingerprint: Fingerprint(
                            app: app.bundleID, title: candidate.title.flatMap { $0.isEmpty ? nil : $0 }),
                        display: main.id, visibility: .shown(frame: candidate.frame),
                        isLeftAlone: candidate.isMinimized || candidate.isAppHidden || candidate.isFullscreen)
                    let member = Member(id: nextIDs.mintMemberID(), app: app.bundleID, window: key, fingerprint: nil)
                    members[member.id] = member
                    placements[member.id] = .free(frame: candidate.frame, display: main.id)
                }
            }
        }
        let workspace = Workspace(
            id: nextIDs.mintWorkspaceID(), number: 1, name: "Workspace 1", members: members,
            arrangements: [currentConfiguration: Arrangement(zoneLayouts: zoneLayouts, placements: placements)])
        workspaces = [workspace]
        desk = Desk(active: workspace.id, previous: nil, view: .normal)
        return []
    }
}
