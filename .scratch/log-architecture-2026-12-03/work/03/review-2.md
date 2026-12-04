VERDICT: APPROVED

Re-review, round 2, of the fixes after review.md (3245c043..632f3e5e) for Issue 03.

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | minor | resolved | 632f3e5e adds "frame follows and size reports" to the button-down list in `docs/spec/persistence-and-recovery.md:251`. It also adds two sentences to the `waitsForButtonUp` doc (`Sources/KokoCore/Workspace/ObservationGate.swift:33-36`) saying they skip the observation too, read per window. That matches the code: `followMove` is guarded by `!observation.isLeftMouseDown` at `WorkspaceState+Observed.swift:666`, and `.doesNotFit` at `:671`. These are the only per-window button reads besides `:204` (first-sighting record, which is not a skip). The change is a comment and a doc only. No spec or source cites a line of `ObservationGate.swift`, so the extra comment line moves no cite. |
| 2 | nit | not fixed (optional, accepted) | `Engine.swift` is untouched by the fix. The `gate?.isSettled == true` read behaves correctly. It is a readability nit only. |

## Acceptance criteria re-checked

- [met] **Spec:** in `docs/spec/persistence-and-recovery.md:251`, the observations sentence keeps its texts. It says that `locked`, `no displays` and the deferrals come from the core's observation gate (`WorkspaceState.observationGate`), never "the gate" alone, and `no main display` from the state after, the value `decide` stops on. It says what "deferred" covers and that the rest is applied; for a display change with the button down it links `displays.md#a-display-change-while-you-drag` instead of re-describing it. It ends with "(the display-change reasons are tested on states built by hand only, never on two displays)". The launch clause quoted under "Problem and evidence" is corrected: a fresh launch takes the observed displays even when its observation is locked, and only a resumed launch keeps the saved displays when its observation was locked or had none. The new tests are in the evidence (`:269`). The line cites this Issue moves are re-pointed: `WorkspaceState+Observed.swift:58` in `docs/spec/windows-come-and-go.md:173` and `:375` in `persistence-and-recovery.md:79`, and any other `WorkspaceState+Observed.swift:<line>` cite under `docs/spec/` whose line the edits move (`zones-drag-and-snap.md`, `zone-resize.md` and `parking-and-rescue.md` cite lines from `:370` on). The event-log bullet of "Multiple displays" (`:292`, added by `logging-audit-2026-12-02` Issue 20) names `displays unsettled`, `reassert pending` and `no main display`. — The fix only extends the button-down list in `:251`, which now also covers frame follows and size reports (`Observed.swift:666`, `:671`). So the claim that the rest is applied is now accurate for a mouse-down observation. The other parts of the sentence (texts, gate attribution, link, closing parenthesis, launch clause) are byte-identical to the state review 1 checked. `Observed.swift` is not changed by the fix, so no cite moves.

## Findings

No new findings. Previous nit 2 stays optional and is not tracked.

## Checks run

- Typecheck `swift build --build-tests && scripts/lint.sh` (relay timeout 540): exit 0.
- `Tests/KokoCoreTests/ObservationGateTests.swift` passed at this tree, relay record: `scripts/test-file.sh Tests/KokoCoreTests/ObservationGateTests.swift` (exit=0).
- Test files cited from records: 1. Test files run: 0. The fix changes no executable code (a doc comment and a spec doc), so no other test file is affected.
- No command was stopped at its bound (no exit 124).
- Scope: the fix touches only `ObservationGate.swift` (comment), `persistence-and-recovery.md:251` and the workflow's own `review.md`. Nothing was weakened or deleted.
