# 44: Run the daily scenarios with the AW as main

**What to build:** Extend the implemented daily E2E scenarios to the owner's AW-main layout while preserving the existing MacBook-main path. Physical MacBook/AW roles, the macOS main display and initial workspace numbers must be modeled separately. Preserve the owner's display arrangement throughout the run.

**Files:** .scratch/real-e2e/issues/44-run-the-daily-scenarios-with-aw-main.md, .scratch/real-e2e/spec.md, e2e/scenarios/, e2e/src/scenarios-test/, e2e/src/safety/preflight.ts, e2e/src/safety/preflight.test.ts, e2e/src/run.ts, e2e/src/run.test.ts, e2e/src/probe/kit.ts, e2e/src/probe/probe-bodies.test.ts, e2e/src/safety/fake-desk.ts

**Blocked by:** 42

**Status:** wontfix

**Priority:** P2

## Evidence and authorized scope

The owner explicitly chose to broaden the scenarios while keeping the AW as main, rather than temporarily using arrangement A. This supersedes the catalogue's arrangement-A-only precondition for the known two-display pair; it does not authorize changing the physical layout, relaxing assertions or rewriting product behavior.

The failed run `20261126-193859-2820375` and its archived display readings show AW main at (0,0), 1920×1080, with the built-in display at (-1470,711), 1470×956. Issue 42 safely refuses this setup but does not adapt the scenario model. The original `fresh` desk and build-01 assume #1 on the MacBook and #2 on AW, while Koko correctly assigns initial #1 to the main display. Dock and focus expectations contain the same main-versus-MacBook assumption. Issue 43's mirror-receipt check remains in place.

## Acceptance criteria

- [x] Resolve physical MB and AW by independent display identity, separately record which is main, and accept both the captured AW-main layout and the legacy MacBook-main layout without displayplacer writes or geometry normalization. Refuse missing, extra, mirrored, ambiguous or inconsistent display identities before a catalogue run takes the desk.
- [x] Derive initial workspace expectations from the documented main-first rule, and adapt scenario setup, commands, workspace hotkeys, checks and narrative consistently. Do not relabel returned product state, renumber workspaces merely to preserve old assertions, or derive expected numbering from the behavior being checked.
- [x] Keep the implemented daily stories on their intended physical screens, including the MacBook's Ai workspace and AW's Dev workspace; adapt first-launch, fresh/rebuilt/carried starts, status labels and leave-state checks across all eleven implemented catalogue scenarios.
- [x] Judge Dock and foreground behavior against the actual targeted display and current main-display facts. Preserve explicit focus, owner-app restrictions, independent geometry checks and existing as-built behavior; no broad skip or weakened assertion may conceal a layout-dependent failure.
- [x] Add regression-first production-runner and scenario/fake-boundary coverage for both layouts, including every implemented catalogue scenario's setup/check path, physical command destinations, workspace numbers, a Dock case and negative controls that catch swapped roles or incorrect numbering. Preserve malformed-layout preflight refusal and all existing safety/recovery controls.
- [x] Update the authoritative scenario contract and reports to distinguish the physical screens from main. Keep six not-yet-implemented catalogue scenarios and hands-only checks explicitly out of this change; record live validation separately after local review and delivery.

E2E: build-01, day-01, day-02, zones-01, day-03, day-04, zones-02, presets-01, presets-02, displays-01, presets-04

## Comments

- Owner instruction: "ampliar os cenários para manter o AW principal". Local implementation, independent review and commits follow the established workflow; no push. Live desktop operation remains a separate AFK phase.
- 2026-11-26: Implementation independently approved at `096261d`. Physical roles, initial main-first numbering, scenario commands/checks and actual Dock targets support the captured AW-main layout and the legacy layout without changing display geometry. Production admission and fixture/body regressions went red then green. Full suite: Swift 1,771; Bun 596 passed, one compiled-native selftest skipped; TypeScript/build/lint passed. Local delivery only, no push. Status remains ready-for-human until the separately monitored live run; the owner was asked for current AFK readiness. See [delivery evidence](../archived/real-e2e/work/44/delivery.md).

- 2026-11-26, owner-authorized live run `20261126-223342-f30f979`, `~/Library/Application Support/koko-spaces-e2e/runs/20261126-223342-f30f979/report.md`: FAIL/1, 10 FAIL and 1 CHECK. Initial geometry/roles/numbering/label and seed checks PASS with AW main; no display mutation. Day-01 stopped at native VS Code focus, then nine starts failed window acquisition. Recovery complete and leftovers empty. This is not a full sign-off; status stays ready-for-human. See [run evidence](../archived/real-e2e/work/live-aw-main-20261126/report.md) and Issue 45.
- 2026-11-28: its code is on main (827f4be); the owner closed the open live validation as wontfix, and it moved to `.scratch/outdated/` so real-e2e could be archived.
