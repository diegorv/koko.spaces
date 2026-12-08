/// The whole workspace state: one value, changed only by `handle(_:)`
/// (ADR-0002) and written to one file (ADR-0005).
package struct WorkspaceState: Equatable, Sendable {
    package var schemaVersion: Int
    /// Bindings recorded in another boot session are invalid.
    package var bootSession: BootSessionID
    /// False while koko runs.
    package var cleanShutdown: Bool
    /// By number, then creation order.
    package var workspaces: [Workspace]
    package var desk: Desk
    /// Managed windows on every display.
    package var windows: [WindowKey: TrackedWindow]
    /// As last observed, main display first.
    package var displays: [Display]
    package var nextIDs: IDCounters
    /// What `koko arrangement save` saved, by profile name, then by
    /// combination (`combination`). Kept in the runtime state, not the
    /// settings: it names workspace and member ids.
    package var savedArrangements: [String: [String: SavedArrangement]] = [:]
    /// Where the windows of apps whose process ended wait for a window of
    /// the app's next process, and the provisional places of windows that
    /// went while their process still ran (ADR-0015).
    package var waitingPlaces: [WaitingPlace] = []
    /// Each place's end of validity and each provisional place's close
    /// time. Transient, never part of the runtime state.
    package var placeClock = PlaceClock()
    /// Each app process's restore burst, or that it gets none. Transient,
    /// never part of the runtime state.
    package var restoreBursts = RestoreBursts()
    /// Each untracked window as `observe` first saw it, managed or not, with
    /// whether the left mouse button was down then: such a window is a tab
    /// torn out of its window and never fills a waiting place. An entry goes
    /// once its window is no longer listed. Transient, never part of the
    /// runtime state.
    package var firstSightings: [RestoreBursts.Sighting: Bool] = [:]
    /// Transient, never part of the runtime state.
    package var drag: DragState = .idle
    /// The eligibility decisions made so far. Transient, never part of the runtime state.
    package var eligibility = Eligibility()
    /// Members that have had focus, most recent first, each once: sending
    /// the front window away focuses the next one. Transient, never part of
    /// the runtime state.
    package var focusHistory: [MemberID] = []
    /// The tracked window that has focus now, as the last `activated` event
    /// or observation left it; nil when the focused window is one koko does
    /// not track. Transient, never part of the runtime state.
    package var focusedWindow: WindowKey?
    /// The focused window as it was when an observation found it gone
    /// (closed): macOS then hands its app's focus to another of its windows,
    /// which can be parked, and `activate` must not follow that handoff. It
    /// applies only while `focusedWindow` still names its window; whatever
    /// takes the focus next ends it. Transient, never part of the runtime
    /// state.
    package var closedFocus: ClosedFocus?
    /// The display hotkeys and menu actions are to act on (ADR-0010): that
    /// of the last activated tracked window (or observation's frontmost
    /// one), the last mouse-down, the last switch, or the display the
    /// focused window crossed to. koko's own activation and untracked
    /// windows leave it alone, except after a click on the bare desktop
    /// (`desktopClickDisplay`), and it is nil once that display goes away.
    /// Transient, never part of the runtime state.
    package var focusedDisplay: DisplayID?
    /// The display of the last mouse-down while it was on the bare desktop,
    /// as long as the readings that click causes last: an activation naming
    /// no tracked window (Finder in front with no window) makes it the
    /// focused display again. After the click a reading can still name the
    /// window that had the keyboard before it and move the focus to that
    /// window's display; the platform's last reading names the app really in
    /// front (MVP 03 Issue 22). A settled observation naming a tracked window
    /// in front after one that named no tracked window in front
    /// (`desktopClickSawNoTrackedFront`) ends it: that window was focused
    /// after the click (⌘Tab), so a dialog or koko's own activation keeps its
    /// display. A mouse-down on a window, a switch, a focus-display,
    /// `newWorkspace`, `cancelNewWorkspace`, a relaunch and that display
    /// going away end it
    /// too. Transient, never part of the runtime state.
    package var desktopClickDisplay: DisplayID?
    /// Whether a settled observation since the bare-desktop click of
    /// `desktopClickDisplay` named no tracked window in front; meaningless
    /// while that is nil. Transient, never part of the runtime state.
    package var desktopClickSawNoTrackedFront = false
    /// The CoreGraphics ids of the untracked windows whose activation is not
    /// an app switch, so `followedParkedWindow` does not follow it: every
    /// window, at any layer, under the last mouse-down (a click in Meet's
    /// picture in picture), and the window an app handed its focus to from
    /// one of its own windows (a close or a minimize). A mouse-down replaces
    /// them; an activation of a tracked window or of an untracked one not
    /// among them clears them, one naming no window does not. Transient, never part of
    /// the runtime state.
    package var unfollowedWindows: Set<UInt32> = []
    /// The new workspace the name prompt asks a name for, while the prompt
    /// is open: from `newWorkspace` until its name is confirmed, it is
    /// cancelled, a switch or build mode ends. Transient, never part of the
    /// runtime state.
    package var namePrompt: WorkspaceID?
    /// True from a display change seen while the left mouse button was down
    /// until the desk re-assert runs on the first observation with the
    /// button up (story 55). Transient, never part of the runtime state.
    package var isDeskReassertPending = false
    /// How far each window of an accordion zone is offset from the next, in
    /// points: the setting, sent by `setAccordionPadding` before the launch
    /// and on each change. Transient, never part of the runtime state, and
    /// kept by a launch.
    package var accordionPadding = AccordionPadding.defaultPoints
    /// The waiting place times of the settings, sent by
    /// `setWaitingPlaceSettings` before the launch. Transient, never part
    /// of the runtime state, and kept by a launch.
    package var waitingPlaceSettings = WaitingPlaceSettings()
    /// Whether a switch to the workspace another display shows moves the
    /// pointer there: the setting, sent by `setPointerFollowsDisplay` before
    /// the launch. Transient, never part of the runtime state, and kept by
    /// a launch.
    package var pointerFollowsDisplay = true
    /// The app rules of the settings, as the last `appRulesChanged` sent
    /// them: a new window of a ruled app joins the rule's workspace. Empty
    /// until that event, so a launch applies none. Transient, never part of
    /// the runtime state.
    package var appRules: [AppRule] = []
    /// The display profiles of the settings, as the last
    /// `displayProfilesChanged` sent them. Transient, never part of the
    /// runtime state.
    package var displayProfiles: [DisplayProfile] = []
    /// The name of the active profile, whose rules give the slots; nil for
    /// none. Transient, as `displayProfiles` is.
    package var activeProfile: String?

    /// The state before the first `launched` event: no workspace yet.
    package init() {
        schemaVersion = RuntimeStateCodec.currentSchemaVersion
        bootSession = BootSessionID(rawValue: 0)
        cleanShutdown = false
        workspaces = []
        desk = Desk(shown: [:], view: .normal)
        windows = [:]
        displays = []
        nextIDs = IDCounters()
    }

    package var mainDisplay: Display? { displays.first(where: \.isMain) }

    /// The displays in the order the menu label, the bar snapshot and
    /// `koko state` list them: the main display first, then the others by
    /// frame, left to right, then top to bottom.
    package var displaysInReadingOrder: [Display] {
        displays.sorted {
            ($0.isMain ? 0 : 1, $0.frame.x, $0.frame.y) < ($1.isMain ? 0 : 1, $1.frame.x, $1.frame.y)
        }
    }

    package var currentConfiguration: DisplayConfigurationID {
        DisplayConfigurationID(displays: displays.map(\.id))
    }

    /// The slot of each connected display that has one, by the active
    /// profile's rules (`SlotRule.slots(of:rules:)`). With no active profile
    /// only the built-in panel has one.
    package var slots: [DisplayID: String] {
        let rules = displayProfiles.first { $0.name == activeProfile }?.rules ?? []
        return SlotRule.slots(of: displays, rules: rules)
    }

    /// The slot each numbered workspace prefers in the active profile
    /// (`DisplayProfile.preferredDisplays`); none with no active profile.
    package var preferredSlots: [Int: String] {
        displayProfiles.first { $0.name == activeProfile }?.preferredDisplays ?? [:]
    }

    /// The connected display whose slot each numbered workspace prefers
    /// (`preferredSlots`); a workspace whose slot no connected display has
    /// has no entry.
    package var preferredDisplays: [Int: DisplayID] {
        let preferred = preferredSlots
        guard !preferred.isEmpty else { return [:] }
        let displayOfSlot = Dictionary(slots.map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
        return preferred.compactMapValues { displayOfSlot[$0] }
    }

    /// The monitor combination a saved arrangement is kept for: the slot of
    /// each connected display (`slots`), an unclassified one by its display
    /// key, sorted and joined by commas, such as `built-in,externo 01`. The
    /// lid state is in it: `built-in` is there exactly when the panel is.
    package var combination: String {
        slotKeys.values.sorted().joined(separator: ",")
    }

    /// `combination` as the screen shows it: the connected displays in
    /// reading order joined by ` + `, such as `Alienware + Built-in`
    /// (`DisplayNames.combination`).
    package var combinationTitle: String {
        DisplayNames.combination(combination, connected: displaysInReadingOrder, slots: slots)
    }

    /// The connected display `id` as the screen shows it
    /// (`DisplayNames.display(_:slot:)`); `DisplayNames.unnamed` when it is
    /// not connected.
    package func displayTitle(_ id: DisplayID) -> String {
        guard let display = displays.first(where: { $0.id == id }) else { return DisplayNames.unnamed }
        return DisplayNames.display(display, slot: slots[id])
    }

    /// The slot of each connected display (`slots`), an unclassified one by
    /// its display key: what a saved arrangement names a display by.
    package var slotKeys: [DisplayID: String] {
        let slots = slots
        return Dictionary(displays.map { ($0.id, slots[$0.id] ?? $0.id.key) }, uniquingKeysWith: { first, _ in first })
    }

    /// After the first `launched` event there is always a workspace.
    package var isLaunched: Bool { !workspaces.isEmpty }

    /// The workspace shown on `display`; nil when it shows none.
    package func shownWorkspace(on display: DisplayID) -> Workspace? {
        workspaces.first { $0.id == desk.shown[display] }
    }

    /// The display hotkeys and menu actions are to act on: the focused
    /// display, else the main display; nil while no main display is known.
    package var targetDisplay: DisplayID? { focusedDisplay ?? mainDisplay?.id }

    /// The workspace shown on `targetDisplay`.
    package var targetWorkspace: Workspace? { targetDisplay.flatMap(shownWorkspace(on:)) }
}

/// A focused window an observation found gone (`WorkspaceState.closedFocus`):
/// its window key, its app's pid and the display it was on.
package struct ClosedFocus: Equatable, Sendable {
    package var window: WindowKey
    package var pid: Int32
    package var display: DisplayID

    package init(window: WindowKey, pid: Int32, display: DisplayID) {
        self.window = window
        self.pid = pid
        self.display = display
    }
}

/// The runtime state's JSON shape (ADR-0005): every stored property but the
/// transient `drag`, `eligibility`, `focusHistory`, `focusedWindow`,
/// `closedFocus`, `focusedDisplay`, `desktopClickDisplay`, `desktopClickSawNoTrackedFront`, `unfollowedWindows`,
/// `accordionPadding`, `waitingPlaceSettings`, `pointerFollowsDisplay`, `placeClock`,
/// `restoreBursts`, `firstSightings`, `appRules`, `displayProfiles` and `activeProfile`, which
/// a decoded state starts afresh.
extension WorkspaceState: Codable {
    private enum CodingKeys: String, CodingKey {
        case schemaVersion, bootSession, cleanShutdown, workspaces, desk, windows, displays, nextIDs,
            savedArrangements, waitingPlaces
    }

    /// One element of `waitingPlaces`, nil when it does not decode, so that
    /// place is dropped and the decoder still moves on to the next one.
    private struct LenientPlace: Decodable {
        let place: WaitingPlace?

        init(from decoder: any Decoder) throws {
            place = try? WaitingPlace(from: decoder)
        }
    }

    /// A file from before `savedArrangements` or `waitingPlaces` decodes
    /// with none (SW-35), and a place that does not decode is dropped alone.
    package init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init()
        schemaVersion = try container.decode(Int.self, forKey: .schemaVersion)
        bootSession = try container.decode(BootSessionID.self, forKey: .bootSession)
        cleanShutdown = try container.decode(Bool.self, forKey: .cleanShutdown)
        workspaces = try container.decode([Workspace].self, forKey: .workspaces)
        desk = try container.decode(Desk.self, forKey: .desk)
        windows = try container.decode([WindowKey: TrackedWindow].self, forKey: .windows)
        displays = try container.decode([Display].self, forKey: .displays)
        nextIDs = try container.decode(IDCounters.self, forKey: .nextIDs)
        savedArrangements =
            try container.decodeIfPresent([String: [String: SavedArrangement]].self, forKey: .savedArrangements)
            ?? [:]
        waitingPlaces =
            try container.decodeIfPresent([LenientPlace].self, forKey: .waitingPlaces)?.compactMap(\.place) ?? []
    }
}
