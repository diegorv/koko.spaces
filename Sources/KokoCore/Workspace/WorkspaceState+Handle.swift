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
    /// template on the main display (OQ-6). No window is read yet, so it starts empty.
    private mutating func firstLaunch(observation: Observation, bootSession: BootSessionID) -> [Effect] {
        self = WorkspaceState()
        self.bootSession = bootSession
        displays = observation.displays.filter(\.isMain) + observation.displays.filter { !$0.isMain }

        var zoneLayouts: [DisplayID: ZoneLayout] = [:]
        if let main = mainDisplay,
            let template = BuiltInTemplates.all.first(where: { $0.name == BuiltInTemplates.defaultName })
        {
            zoneLayouts[main.id] = ZoneLayout(copying: template, ids: &nextIDs)
        }
        let workspace = Workspace(
            id: nextIDs.mintWorkspaceID(), number: 1, name: "Workspace 1",
            arrangements: [currentConfiguration: Arrangement(zoneLayouts: zoneLayouts, placements: [:])])
        workspaces = [workspace]
        desk = Desk(active: workspace.id, previous: nil, view: .normal)
        return []
    }
}
