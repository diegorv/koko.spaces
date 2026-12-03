# 03: A monitor named late on a live replug still gets its saved arrangement

**What to build:** On a live monitor reconnection whose name, and so its profile slot, arrives only in a later observation, koko applies the saved arrangement of the combination once the name arrives, instead of keeping the fallback desk that the next Quit saves over the saved arrangement.

**Blocked by:** none

**Status:** ready-for-agent
Original audit number: 02
Priority: owner-prioritized (2026-12-01). **Does not affect the owner's current setup:** the only profile (`home`) names the Alienware by UUID, and a UUID rule matches before and without the name (`SlotRule.rule(for:in:)`). It matters for name rules, which the Displays page's "Name This Display…" dialog creates by default ("Name contains").

## Problem and evidence

With a name-only rule, the first observation after a replug sees the monitor without a name (`""` in production: `NSScreen.localizedName` is non-optional, `LiveDisplayProvider.swift:23`; `SlotRule.swift:97` treats `""` and nil alike). The display set changed, so `adoptDisplays` runs and the returning monitor gets back the workspace it showed before (`WorkspaceState+DisplayAssignment.swift:32-43`); the combination is `built-in,<display key>`, which has nothing saved, so koko only says `no saved arrangement` (`WorkspaceState+Observed.swift:272`). On the next observation the name arrives: the profile choice notices it (`WorkspaceState+ProfileChoice.swift:13`), but `hasSameDisplays` (`:287`) compares only IDs, main display and frames, so the observation counts as unchanged and settled. The combination now reads `built-in,desk` (`WorkspaceState.swift:167`), yet line 272 restores only when the set of display IDs changed, and `isSettled` also skips the desk re-assert (`:369`). Quit then finds a saved arrangement for `built-in,desk` and overwrites it with the fallback desk (`WorkspaceState+Relaunch.swift:273` → `WorkspaceState+SavedArrangements.swift:50`).

Re-run at `b06c2ce9` (Sources unchanged since the audit): `AuditDisplayLateNameTests` (the ticket's test, name nil) fails at lines 28 and 30, expected workspace 3, got 2, on the live desk and in the saved arrangement after Quit. `AuditLateDisplayNameTests` (the profiles audit's copy, name `""`, roles swapped) fails the same way. Both drive the real `handle(.observed)` → `chooseProfile` → `observe` path. No live run has shown a late name; whether macOS delivers one on hotplug is unconfirmed.

The spec allows today's behaviour: `docs/spec/displays.md:43` applies a saved arrangement "when a display change changes which displays are connected". This ticket changes that rule. It does not touch [preferred-display-switch](../../archived/preferred-display-switch/) (no-display switches), and the rule that a saved arrangement overrides the preferred display (`Sources/KokoCore/Workspace/WorkspaceState+DisplayAssignment.swift:29`, ADR-0011, `docs/spec/displays.md:109`) still holds.

[Discovery](../work/03/discovery.md) · [Investigation and reproduction](../work/evidence/audit_displays.md) · [Validation ledger](../work/validation.md)

## Acceptance criteria

- [ ] Spec: `displays.md:43` also applies the saved arrangement when a live observation completes the classification of a monitor that arrived without a name, with the late name as the example. The save on Quit (`:39`) is unchanged.
- [ ] Late name (`""`, and nil) after a live replug: the monitor shows the saved workspace with its variant and placements, through the same display-change path as a replug with a stable name (desk re-assert included); a Quit afterwards leaves the saved row as it was.
- [ ] The late apply runs once. Afterwards a repeated identical observation and a frame-only change emit no restore, and a switch made after the apply survives them and is what Quit saves.
- [ ] A late name that also changes the active profile applies the new profile's arrangement.
- [ ] Two monitors whose names arrive in different observations end on the full combination's arrangement.
- [ ] Controls that apply nothing: a replug where the name arrives with the display (it applies at once, as today); a name that disappears and comes back without a replug; `koko profile use`, `display-rule add` and `display-rule rename`; a late name whose full combination has nothing saved (fallback desk kept, one `no saved arrangement` line); a name that never arrives (Quit leaves the saved row untouched).
- [ ] Unchanged: no saved-arrangement apply at launch or relaunch (archived `display-profiles/work/03/discovery.md:27`). Add the missing test that a relaunch whose combination changes applies nothing.
- [ ] Engine test: the late apply's parks and restores reach the window system (the Engine classifies re-parks by `before.hasSameDisplays`, `Engine.swift:503`; they must not be swallowed by the re-park guards or rate cap).
- [ ] No pointer move from the late apply.
- Multi-display: every behaviour here involves two or more displays. All are covered by core and Engine tests only; none is hand-checked.

Desk behaviour that only hands can check: add an entry to `docs/manual-checks.md` (procedure in the discovery). No `E2E:` line: `displays-01` has no unplug, profile or saved arrangement, so it cannot exercise this.

## Comments

- 2026-12-01: Audited at 8a893529923ce3ef7d343f73a1893a4cae272249. Reproduction uses synthetic inputs or temporary files. No product fix or live E2E was performed.
- 2026-12-01: Owner approved the fourteen-ticket breakdown and publication in the conversation ("Publicar os 14 tickets").
- 2026-12-01: Refined after an independent ticket review, a regression-risk review and a discovery pass that re-ran both reproductions at `b06c2ce9` and prototyped the fix (about 20 lines; KokoCoreTests 1695 and KokoPlatformTests 593 green; then discarded). Changes: framed as a spec change of `displays.md:43`; "pending live replug" defined; the `displays-01` E2E line replaced by a manual check; must-keep controls and the Engine re-park risk added. Checked `settings.json`: the owner's rule is UUID-based, so the bug does not hit today's setup. Owner prioritized this ticket with 01, 11 and 12; implementation not started.
- 2026-12-03: From the audit of `log-architecture-2026-12-03`: its Issue 03 moves `isSettled` into one `ObservationGate` query that `decide`, `apply` and `handle` read. The two Issues edit the same lines and nothing orders them; that Issue's **Order** paragraph says what to do in each landing order. If it landed first, the late classification here cannot be part of that query, which is asked before the displays are adopted: it reaches the transition line and the re-park set as a value the rule hands out, and the line it then writes is a text for the owner to approve.
