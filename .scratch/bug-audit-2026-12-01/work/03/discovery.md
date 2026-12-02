# 03 discovery: a monitor named late on a live replug still gets its saved arrangement

At `b06c2ce9` (Sources unchanged since the audited `8a893529`), a live replug whose monitor name arrives one observation late keeps the fallback desk, and the next Quit saves it over the combination's saved arrangement. The owner's current rule is UUID-based and is not affected. See [issue 03](../../issues/03-restore-late-classified-desk.md).

## Reproduction

Copy `AuditDisplayLateNameTests.swift` (this ticket, name nil) and `AuditLateDisplayNameTests.swift` (profiles audit's variant, name `""`, roles swapped) from the main checkout's git-ignored `tmp/audit-2026-12-01/` into `Tests/KokoCoreTests/`, then `swift test --filter AuditDisplayLateNameTests` and `--filter AuditLateDisplayNameTests`. Both fail on the live desk and after Quit (expected 3, got 2; the variant: expected 2, got 3). Turn them into the first tests below.

## Path (under `Sources/KokoCore/Workspace/`)

1. Replug, no name: `WorkspaceState+Observed.swift:134-141` adopts the new display set; `WorkspaceState+DisplayAssignment.swift:32-43` gives the monitor back its previous workspace; no slot → combination `built-in,<key>` → `:272` only announces `no saved arrangement` (`WorkspaceState+SavedArrangements.swift:83-88`).
2. Name arrives: `WorkspaceState+ProfileChoice.swift:12-16` (profile chosen before the observation is applied, `WorkspaceState+Handle.swift:73-75`) sees the name; `decide` → `hasSameDisplays` (`:287`) compares IDs, main display and frames only → same configuration; `Observed.swift:137` copies the name in; `combination` (`WorkspaceState.swift:167`) becomes `built-in,desk`.
3. Not applied: `Observed.swift:272` restores only when `currentConfiguration != outgoing` (IDs only); `isSettled` is true, so `apply` (`:369`) skips `reassertDeskOnNewDisplays`.
4. Quit: `WorkspaceState+Relaunch.swift:273` → `saveArrangement` (`SavedArrangements.swift:35-52`) overwrites `built-in,desk`.
- Apply itself: `restore()` (`SavedArrangements.swift:115-191`): switches displays (`:150-163`), ends build mode (`:164`), replaces each saved workspace's live arrangement (`:183-189`).
- UUID rules match first and need no name: `SlotRule.rule(for:in:)` (`SlotRule.swift:~94-102`).

## Files that change

- `WorkspaceState.swift`: a transient `namelessArrivals: Set<DisplayID>` (not persisted); name it in the `Codable` doc list near `:215` as not written.
- `Observed.swift`, `decide`, before adopting: remember `outgoingCombination = combination` and the IDs already connected. After adopting:
  - `isLateClassification` = a display in `namelessArrivals` now has a non-empty name **and** `combination != outgoingCombination`;
  - prune the set: drop displays that got a name or are gone;
  - only when `allowsCrossings` is true (live observations; relaunch passes false), add newly connected displays that have no name;
  - `isSettled = isSettled && !isLateClassification`, so the desk re-assert runs as on any display change;
  - `:272` restores on `configurationChanged || isLateClassification`.
- `Tests/KokoPlatformTests/Support/RandomEngineRun.swift:842` `persisted(_:)`: `state.namelessArrivals = []`, otherwise the random Engine test fails ("the last runtime state written is not the Engine's state"). This is test support for a transient field, not a weakened assertion.
- `docs/spec/displays.md:43` and a new `docs/manual-checks.md` entry.

Prototype of exactly this: about 20 lines; both audit tests and control tests passed; KokoCoreTests 1695 and KokoPlatformTests 593 green. Discarded afterwards.

Why this rule is safe: the set is armed only by a live observation in which a display arrived without a name, and an entry is removed as soon as its name arrives, so the apply runs once. Identical observations, frame-only changes, a name that flickers without a replug, `koko profile use` and rule edits (separate `displayProfilesChanged` events) never trigger it. Relaunch never arms it.

## Plan (test first, one commit each)

1. `SavedArrangementTests` (or a new suite), through `state.handle(.observed(Fixtures.observation(...)))`: late name (`""` and nil as a parameter) restores the saved workspace, variant and placements on the live desk; Quit keeps the saved row. Red, then the change.
2. Controls in the same suite: stable-name replug applies at once and leaves no pending entry; switch after the late apply survives identical and frame-only observations and is what Quit saves; name gone and back without a replug → no second apply; late-name observation returns re-assert effects, the next identical one none; late name with nothing saved → one HUD line, desk unchanged; late name that changes profile → the new profile's arrangement; two monitors named in different observations → full combination's arrangement; name never arrives → Quit leaves the saved row.
3. `RelaunchTests` or `SavedArrangementTests`: a relaunch whose combination changes applies nothing (missing today).
4. Engine test (`EngineQuitSavesArrangementTests` style): the late apply's parks and restores reach the fake window system despite the re-park classification at `Engine.swift:503`; no pointer move.
5. Spec line and manual check.

Focused checks: `scripts/test-file.sh` on `SavedArrangementTests`, `ProfileChoiceTests`, `MonitorPreferenceTests`, `OwnerDisplayChangeTests`, `InvariantTests`, `EngineQuitSavesArrangementTests`; then the full `swift test`.

## Defaults taken

- No time limit and no cancel on owner actions for a pending late apply: the gap is normally one observation (scans and a 2 s timer, `Engine+Observing.swift:47`), and a stable-name replug already replaces the desk the same way. See question 2.
- The interim `no saved arrangement` HUD line stays (no suppression).
- A `koko profile use` made before the name arrives does not cancel the late apply; this matches the spec that a late name counts as a display change.
- Build on `restore()` plus the re-assert, not `switchTo` (which moves the pointer and is where preferred-display-switch Issue 01 adds pointer moves). Expect merge conflicts with that feature in `WorkspaceState+Handle.swift` if both land together.

## Hand check to add to `docs/manual-checks.md` (two displays)

1. In profile `home`, add a name rule for the AW2724HF ("Name This Display…", Name contains) or temporarily replace its UUID rule; save the arrangement.
2. Switch the Alienware to another workspace, unplug, replug.
3. Watch `koko state` during the replug: record whether the display ever shows as unclassified. If it never does, the late-name path stays covered by tests only.
4. Compare `koko state` and `koko arrangement show` before and after Quit: the saved workspace is shown and the saved row is unchanged.
5. Restore the UUID rule afterwards.

## Open questions for the owner (none block the build)

1. Is an empty `localizedName` on hotplug actually seen on your monitors? Unconfirmed; step 3 of the hand check answers it.
2. Should the owner's own desk edits in the seconds before a late name cancel the pending apply (with a short time limit, e.g. 10 s)? Default: no.
3. Should the interim `no saved arrangement` line be held back while a display has no name? Default: no.

## Not verified

No live replug; whether macOS delivers late names on this hardware; a late name that is a non-empty placeholder rather than `""` would not arm the set (no evidence either way). Lid close/open is unaffected (the built-in panel is classified by `isBuiltIn`); display sleep sends empty observations, which are ignored (`Observed.swift:57`).
