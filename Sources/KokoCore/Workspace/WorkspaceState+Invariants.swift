import Foundation

extension WorkspaceState {
    /// Every invariant the state breaks right now; empty when all hold.
    package func invariantViolations() -> [InvariantViolation] {
        var violations: [InvariantViolation] = []
        func report(_ invariant: Invariant, _ detail: String) {
            violations.append(InvariantViolation(invariant, detail))
        }
        let workspaceIDs = Set(workspaces.map(\.id))
        let configuration = currentConfiguration

        // 1
        for (name, entries) in [("shown", desk.shown), ("previous", desk.previous), ("returning", desk.returning)] {
            for (display, workspace) in entries where !workspaceIDs.contains(workspace) {
                report(.deskRefersToExistingWorkspaces, "\(name) \(workspace) on \(display.key) is missing")
            }
        }
        let shownKeys = Set(desk.shown.keys)
        let connected = Set(displays.map(\.id))
        if isLaunched, shownKeys != (mainDisplay == nil ? [] : connected) {
            report(
                .deskRefersToExistingWorkspaces,
                "shown on \(shownKeys.map(\.key).sorted()), not on \(connected.map(\.key).sorted())")
        }
        for display in desk.returning.keys where connected.contains(display) {
            report(.deskRefersToExistingWorkspaces, "returning on connected \(display.key)")
        }
        let returning = Set(desk.returning.values)
        for (display, workspace) in desk.held
        where !connected.contains(display) || desk.shown[display] != workspace || !returning.contains(workspace) {
            report(.deskRefersToExistingWorkspaces, "held \(workspace) on \(display.key) is no shown returning one")
        }

        // 2
        var memberships: [WindowKey: Int] = [:]
        for workspace in workspaces {
            for member in workspace.members.values {
                guard let key = member.window else {
                    report(.everyWindowInExactlyOneWorkspace, "member \(member.id) has no window")
                    continue
                }
                memberships[key, default: 0] += 1
                if windows[key] == nil {
                    report(.everyWindowInExactlyOneWorkspace, "member \(member.id) points at untracked \(key)")
                }
            }
        }
        for key in windows.keys where memberships[key, default: 0] != 1 {
            report(.everyWindowInExactlyOneWorkspace, "\(key) is in \(memberships[key, default: 0]) workspaces")
        }

        // 3, through the active variant; a workspace whose active variant is
        // out of range breaks invariant 11 instead.
        func activeArrangements(of workspace: Workspace) -> [DisplayConfigurationID: Arrangement] {
            workspace.variants.indices.contains(workspace.activeVariant) ? workspace.arrangements : [:]
        }
        for workspace in workspaces where workspace.variants.indices.contains(workspace.activeVariant) {
            let placements = workspace.arrangements[configuration]?.placements ?? [:]
            for member in workspace.members.keys where placements[member] == nil {
                report(.everyMemberPlaced, "member \(member) of \(workspace.id) has no placement")
            }
        }

        // 4 and 5. Invariant 4 holds while koko runs: after `quit` every
        // window is shown on purpose.
        var shownOn: [WindowKey: DisplayID] = [:]
        for (display, id) in desk.shown {
            guard let workspace = workspaces.first(where: { $0.id == id }) else { continue }
            for member in workspace.members.values { member.window.map { shownOn[$0] = display } }
        }
        for window in windows.values {
            let isParked = if case .parked = window.visibility { true } else { false }
            switch desk.view {
            case .normal, .building:
                guard !window.isLeftAlone, !cleanShutdown, !isDeskReassertPending else { continue }
                if (shownOn[window.key] != nil) == isParked {
                    report(.deskShowsTheActiveWorkspace, "\(window.key) is \(isParked ? "parked" : "shown")")
                } else if let display = shownOn[window.key], display != window.display {
                    report(
                        .deskShowsTheActiveWorkspace,
                        "\(window.key) is on \(window.display.key), its workspace on \(display.key)")
                }
            case .showingAll:
                if isParked { report(.showAllParksNothing, "\(window.key) is parked") }
            }
        }

        // 6
        func isOnAKnownDisplay(_ frame: Frame) -> Bool {
            displays.contains { $0.frame.rect.contains(frame.center) }
        }
        for window in windows.values {
            if case .parked(let lastShown) = window.visibility, !isOnAKnownDisplay(lastShown) {
                report(.framesOnAKnownDisplay, "\(window.key) was last shown on no display")
            }
        }
        for workspace in workspaces {
            for (member, placement) in activeArrangements(of: workspace)[configuration]?.placements ?? [:] {
                if case .free(let frame, _) = placement, !isOnAKnownDisplay(frame) {
                    report(.framesOnAKnownDisplay, "member \(member) is placed on no display")
                }
            }
        }

        // 7
        let numbers = workspaces.compactMap(\.number)
        if Set(numbers).count != numbers.count {
            report(.numbersUniqueAndInRange, "numbers \(numbers) repeat")
        }
        for number in numbers where !(1...9).contains(number) {
            report(.numbersUniqueAndInRange, "number \(number) is out of range")
        }

        // 8
        for window in windows.values where !connected.contains(window.display) {
            report(.windowsOnAConnectedDisplay, "\(window.key) is on \(window.display.key)")
        }

        // 9
        if Set(desk.shown.values).count != desk.shown.count {
            report(.noWorkspaceShownTwice, "shown \(desk.shown.values.map(\.rawValue).sorted()) repeat")
        }

        // 10
        switch (desk.view == .building, desk.buildDisplay) {
        case (true, nil): report(.buildDisplayWhileBuilding, "building with no build display")
        case (false, let display?):
            report(.buildDisplayWhileBuilding, "build display \(display.key) outside build mode")
        case (true, let display?) where !connected.contains(display):
            report(.buildDisplayWhileBuilding, "build display \(display.key) is not connected")
        case (true, _?), (false, nil): break
        }

        // 11
        for workspace in workspaces {
            let variants = workspace.variants
            if !(1...Workspace.maximumVariants).contains(variants.count) {
                report(.variantsWellFormed, "\(workspace.id) has \(variants.count) variants")
            }
            if !variants.indices.contains(workspace.activeVariant) {
                report(.variantsWellFormed, "\(workspace.id) has active variant \(workspace.activeVariant)")
            }
            var names: Set<String> = []
            for variant in variants {
                let trimmed = variant.name.trimmingCharacters(in: .whitespacesAndNewlines)
                if trimmed.isEmpty || trimmed != variant.name || !names.insert(trimmed.lowercased()).inserted {
                    report(.variantsWellFormed, "\(workspace.id) has variant name \"\(variant.name)\"")
                }
                for arrangement in variant.arrangements.values {
                    for member in arrangement.placements.keys where workspace.members[member] == nil {
                        report(.variantsWellFormed, "\(workspace.id) variant \"\(variant.name)\" places \(member)")
                    }
                }
            }
        }

        // 12
        for workspace in workspaces {
            for variant in workspace.variants {
                for (key, arrangement) in variant.arrangements {
                    let label = "\(workspace.id) variant \"\(variant.name)\" in \(key.rawValue)"
                    let zones = Set(arrangement.zoneLayout?.zones.map(\.id) ?? [])
                    var seated: Set<BundleID> = []
                    for (zone, apps) in arrangement.seats.sorted(by: { $0.key.rawValue < $1.key.rawValue }) {
                        if !zones.contains(zone) { report(.seatsInTheLayout, "\(label) seats zone \(zone.rawValue)") }
                        if apps.isEmpty { report(.seatsInTheLayout, "\(label) seats no app in \(zone.rawValue)") }
                        for app in apps where !seated.insert(app).inserted {
                            report(.seatsInTheLayout, "\(label) seats \(app.rawValue) twice")
                        }
                    }
                }
            }
        }

        // 13
        let members = Set(workspaces.flatMap(\.members.keys))
        var places: Set<MemberID> = []
        for place in waitingPlaces {
            if !workspaceIDs.contains(place.workspace) {
                report(.waitingPlacesWellFormed, "place \(place.member) names missing \(place.workspace)")
            }
            if members.contains(place.member) || !places.insert(place.member).inserted {
                report(.waitingPlacesWellFormed, "place \(place.member) is also a member or another place")
            }
        }
        for workspace in workspaces {
            for variant in workspace.variants {
                for (key, arrangement) in variant.arrangements {
                    for member in arrangement.remembered.keys.sorted(by: { $0.rawValue < $1.rawValue })
                    where !members.contains(member) && !places.contains(member) {
                        report(
                            .waitingPlacesWellFormed,
                            "\(workspace.id) variant \"\(variant.name)\" in \(key.rawValue) remembers \(member)")
                    }
                }
            }
        }

        return violations
    }
}
