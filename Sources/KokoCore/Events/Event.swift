import CoreGraphics
import Foundation

/// An input to `WorkspaceState.handle(_:)`. Each case is handled by an
/// exhaustive switch (SW-40), so a new case lists every place it must be handled.
package enum Event: Equatable, Sendable {
    /// koko started. `persisted` is the runtime state read from disk, nil
    /// when there is none; `variants` is the variants entry of the settings
    /// read at launch (`adoptVariantDefinitions`).
    case launched(
        persisted: WorkspaceState?, observation: Observation, bootSession: BootSessionID,
        variants: [Int: [VariantDefinition]] = [:])
    /// A fresh observation, taken after an Accessibility, NSWorkspace, display or timer signal.
    case observed(Observation)
    /// A park of the window was carried out, and the window then reported
    /// its top-left at `topLeft`: where macOS put it, which can be above the
    /// requested park point.
    case parkLanded(window: WindowKey, topLeft: CGPoint)
    /// An app was activated (⌘Tab, the Dock, a click) or its focused window changed. `focusedWindow`
    /// is the CoreGraphics id of the app's focused window, nil when it has none.
    case activated(pid: Int32, focusedWindow: UInt32?)
    /// A menu row, or `koko switch`: show a workspace on `display`; for the
    /// one it shows, re-assert the desk. Nil means the target display
    /// (`WorkspaceState.targetDisplay`); the menu sends nil. A display that
    /// is not connected changes nothing.
    case switchTo(WorkspaceID, display: DisplayID? = nil)
    /// ⌃⌥⌘ and a digit, or `koko://switch`: switch `display` to the
    /// workspace with that number, or announce that there is none. Nil
    /// means where the workspace is shown, else its own display, and the
    /// pointer follows (ADR-0017); the hotkeys send nil. A display that is
    /// not connected changes nothing and announces nothing.
    case switchToNumber(Int, display: DisplayID?)
    /// `koko switch` with no `--display`: the workspace where a display
    /// shows it, else on its own display, as `switchToNumber` with no
    /// display places it (ADR-0017), for a workspace with no number too.
    /// It never moves the pointer: agents run koko in the background, and
    /// the owner keeps the mouse.
    case switchToOwnDisplay(WorkspaceID)
    /// ⌃⌥⌘B: switch the target display to its `previous`, like `cd -`; with
    /// none, nothing changes.
    case switchToPrevious
    /// ⌃⌥⌘C: focus the next window stacked in the front window's zone.
    case cycleZone
    /// ⌃⌥⌘ and F1–F9: put the front window in zone n of the target display's
    /// workspace. `seats` (`koko zone --window front --seat`) also seats its
    /// app there; the hotkey never sets it.
    case putFrontWindowInZone(Int, seats: Bool = false)
    /// ⌃⌥⌘⇧ and a digit: move the front window to the workspace with that number.
    case sendFrontWindow(toNumber: Int)
    /// `koko send --window`: move the window with that key to the workspace,
    /// shown or parked, wherever it is. It comes from the CLI and focuses
    /// nothing, so the caller keeps the keyboard.
    case sendWindow(WindowKey, to: WorkspaceID)
    /// `koko zone --window`: put the window with that key in zone n of its
    /// own workspace, on the display that shows it. It comes from the CLI
    /// and focuses nothing. `seats` (`--seat`) also seats its app there.
    case putWindowInZone(WindowKey, zone: Int, seats: Bool = false)
    /// `koko focus`: raise the window with that key and activate its app,
    /// when it is tracked, not left alone and shown; otherwise nothing. It
    /// changes no state: the `activated` event that macOS's report of the
    /// focus causes does the focus bookkeeping, as after a click.
    case focusWindow(WindowKey)
    /// `koko focus-display`: that display becomes the focused display and
    /// its front window is focused, or koko is activated when it shows none.
    /// No mode ends and no window moves. A display that is not connected
    /// changes nothing.
    case focusDisplay(DisplayID)
    /// Create the next numbered, empty workspace and start building it.
    case newWorkspace
    /// `koko new`: create a workspace as `newWorkspace` mints one, named
    /// `name` once trimmed (nil or blank keeps "Workspace n"), and show it
    /// on `display` with the effects of a switch there, with no name prompt
    /// and no build mode. Nil means the target display; a display that is
    /// not connected changes nothing.
    case createWorkspace(name: String?, display: DisplayID?)
    /// Cancel or Esc at the name prompt: discard the new workspace and switch back.
    case cancelNewWorkspace
    /// Enter (true) or leave (false) build mode for the active workspace.
    case setBuildMode(Bool)
    /// ⌃⌥⌘M: leave build mode while building, otherwise enter it.
    case toggleBuildMode
    /// Copy `template` into the active workspace's zone layout for `display`.
    case chooseTemplate(Template, on: DisplayID)
    /// `koko template`: copy `template` into the zone layout of
    /// `workspace`, shown on any display or hidden, as `chooseTemplate`
    /// does, with no build mode needed and none entered.
    case applyTemplate(Template, to: WorkspaceID)
    /// The build-mode panel's Accordion row: mark `zone` of the layout on the
    /// build display `on` accordion in that direction, or unmark it with nil.
    case setAccordion(AccordionDirection?, zone: ZoneID, on: DisplayID)
    /// The accordion padding setting, in points: sent before `launched` and
    /// on every change.
    case setAccordionPadding(Double)
    /// The waiting place times of the settings (`WaitingPlaceSettings`):
    /// sent before `launched`, whose relaunch reads the validity.
    case setWaitingPlaceSettings(WaitingPlaceSettings)
    /// The `pointerFollowsDisplay` setting: sent before `launched`.
    case setPointerFollowsDisplay(Bool)
    /// The app rules of the settings: sent right after `launched` and on
    /// every change, so the next observation uses them.
    case appRulesChanged(rules: [AppRule])
    /// The display profiles of the settings, with their monitor preferences,
    /// and the name of the active one: sent right after `launched` and on
    /// every change. The core classifies
    /// the connected displays with the active profile's rules at once
    /// (`WorkspaceState.slots`); no window moves.
    case displayProfilesChanged(profiles: [DisplayProfile], active: String?)
    /// `koko arrangement save`: save the desk for the active profile and the
    /// connected combination, replacing what was saved there, stamped with
    /// `at`, the wall-clock time the Engine read when it was asked: the core
    /// has no wall clock. No window moves.
    case saveArrangement(at: Date)
    /// `koko arrangement apply`: apply what was saved for the active profile
    /// and the connected combination, as plugging that combination in does.
    case applyArrangement
    /// `koko arrangement remove`: forget what was saved for the active
    /// profile and `combination`. No window moves.
    case removeArrangement(combination: String)
    /// ⌃⌥⌘L: arrange the workspace on the target display by its next
    /// variant, after the last its first.
    case cycleVariant
    /// ⌃⌥⌘⇧→ or ⌃⌥⌘⇧←: the target display's workspace moves to the next
    /// (or previous) display, as `moveWorkspaceToDisplay` moves it.
    case moveShownWorkspace(DisplayDirection)
    /// ⌃⌥⌘→ or ⌃⌥⌘←: the target display's workspace takes the next number
    /// up (or down), exchanging it with the workspace that held it, or just
    /// taking it when none did; nothing moves.
    case reorderWorkspace(ReorderDirection)
    /// `koko renumber`: the workspace takes the number, 1-9, exchanging it
    /// with the workspace that held it, or just taking it when none did; the
    /// rule the reorder shares. Nothing moves.
    case renumberWorkspace(WorkspaceID, to: Int)
    /// `koko move-workspace` of a workspace another display shows: `from`'s
    /// workspace goes to `to`, the one `to` showed is hidden, and `from`
    /// shows a hidden workspace that prefers it, else an empty one, else a
    /// new one. `to` becomes the focused display, with the moved workspace's
    /// front member focused there. The same display twice, or a display that
    /// shows no workspace, changes nothing.
    case moveWorkspaceToDisplay(from: DisplayID, to: DisplayID)
    /// `koko swap`: `from` and `to` swap their shown workspaces, and `to`
    /// becomes the focused display, with the moved workspace's front member
    /// focused there. The same display twice, or a display that shows no
    /// workspace, changes nothing.
    case swapShownWorkspaces(from: DisplayID, to: DisplayID)
    /// The build-mode panel's variant row: arrange the workspace on the
    /// build display `display` by its variant at that index.
    case chooseVariant(Int, on: DisplayID)
    /// `koko variant`: arrange the workspace, shown on any display or
    /// hidden, by its variant at that index, from 0, as `chooseVariant`
    /// does, with no build mode needed and none entered.
    case applyVariant(Int, to: WorkspaceID)
    /// `koko variant --gather` and the build panel's Gather: the workspace
    /// shown on `display` takes, for each app its active variant seats and
    /// it has no window of, one parked window of that app from a hidden
    /// workspace. No variant change gathers by itself.
    case gather(on: DisplayID)
    /// "New variant…": a copy of the active variant of the workspace on the
    /// build display, under `named`, which becomes the active one.
    case addVariant(named: String, on: DisplayID)
    /// A variant's Rename…, for the workspace on the build display.
    case renameVariant(Int, to: String, on: DisplayID)
    /// A variant's Delete…, for the workspace on the build display.
    case deleteVariant(Int, on: DisplayID)
    /// `koko variant-add`: `addVariant`'s unguarded twin, for the
    /// workspace, shown on any display or hidden, with no build mode needed
    /// and none entered.
    case createVariant(named: String, in: WorkspaceID)
    /// `koko variant-rename`: `renameVariant`'s unguarded twin, for the
    /// workspace, shown or hidden; the index is from 0.
    case nameVariant(Int, to: String, in: WorkspaceID)
    /// `koko variant-delete`: `deleteVariant`'s unguarded twin, for the
    /// workspace, shown or hidden; the index is from 0.
    case removeVariant(Int, in: WorkspaceID)
    /// `koko seat`: seat the app in zone `zone`, its 1-based number in
    /// layout order, of the variant at `variant`, from 0, of the workspace,
    /// shown or hidden, in the arrangement of the current display
    /// configuration, as a snap seats it. No window moves.
    case seatApp(BundleID, zone: Int, variant: Int, in: WorkspaceID)
    /// `koko unseat`: take the app out of every zone of the variant at
    /// `variant`, from 0, of the workspace, shown or hidden, in the
    /// arrangement of the current display configuration. No window moves.
    case unseatApp(BundleID, variant: Int, in: WorkspaceID)
    /// Give a workspace a new name; its number never changes.
    case rename(WorkspaceID, to: String)
    /// ⌃⌥⌘0: show every window, parked ones back at their last shown frame,
    /// until the next switch or build mode.
    case showAll
    /// Delete a workspace from `display`: its windows join `into`, the
    /// workspace `koko delete --into` or the alert named. Nil `into` is the
    /// one `deleteDestination` picks from `display`, as the alert names it:
    /// the workspace shown there, or, for a workspace a display shows, the
    /// one that display switches to. Nil `display`, or one that is not
    /// connected, means the target display: unlike a switch, a Delete
    /// confirmed in an alert whose display was unplugged still deletes.
    case delete(WorkspaceID, display: DisplayID?, into: WorkspaceID? = nil)
    /// A mouse event from the listen-only tap, or a ⇧ change during a drag.
    case pointer(PointerEvent)
    /// The user chose Quit: the last event before koko writes the runtime state and terminates.
    /// `at` is the wall-clock time the save at the quit is stamped with, as `saveArrangement`'s.
    case quit(at: Date)
}
