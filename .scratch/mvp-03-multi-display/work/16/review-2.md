VERDICT: APPROVED

Re-review, round 2, of the fix commit b2b8266 (`git diff 9a66ccf..HEAD`: `docs/spec/displays.md`, `docs/spec/zone-resize.md` and the Resolution in `work/16/review.md`). No source or test file changed in the fix round.

## Previous findings

| # | Severity | Finding | Status | Evidence |
|---|----------|---------|--------|----------|
| 1 | minor | `docs/spec/displays.md:226` Not-covered bullet said snapping, the overlay and divider resize work only on the main display | resolved | The whole bullet is removed (b2b8266). `grep "Issues 13 and 16"` in `docs/` finds nothing. The removal is right: Issue 13 brought snap and the overlay to every display and this branch brings divider resize. |
| 2 | nit | drag-hold evidence cited `WorkspaceState+Observed.swift:313`, a doc comment line | resolved | `docs/spec/zone-resize.md:158` now cites `:354`; `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:354` is `if drag.grab?.window == key { return .stays }`. |
| 3 | nit | stale `WorkspaceState+Pointer.swift` ranges at `zone-resize.md:122` and `:128` | resolved | `:130-137` is the tolerance and moved-edges table, `:95-104` is the `moveDividers` call and the free-placement fallback, `:183-194` is `grab(at:over:)`. Each checked against the branch source. |

## Acceptance criteria re-checked

- [met] docs/spec/zone-resize.md describes divider resize on any display, with its multi-display status. None of `:3`, `:88`, `:128`, `:155`, `:159-163` and `:186` still says that only the main display's layout changes, that a cross-display resize removes the window, or that other displays are untracked. — The fix only changed evidence citations at `:122`, `:128` and `:158`; the prose that round 1 found compliant is unchanged, and the Multiple displays section still gives the status (core- and Engine-tested on arrangement A, owner's hand check pending, three displays not checked).
- [not met] Manual check after install (owner; recorded in Comments): in arrangement A, moving the divider between two snapped windows on the AW2724HF resizes both, and the MacBook's windows do not move. — Still the owner's to run after install; the Issue's Comments record it as not run yet. It does not hold back the verdict.

## Findings

1. nit — `docs/spec/displays.md:263`: the per-area summary still says "Drag, zones, zone resize, build mode, focus border … main display only", which this branch (and Issue 13) make false for zone resize. Round 1 did not name this line and it predates the fix round. Fix: in Issue 17's spec pass, or here if deliver prefers, drop "zone resize" from that "main display only" list and point to `zone-resize.md#multiple-displays`.

## Other checks

- Typecheck: `swift build --build-tests` exit 0 and `scripts/lint.sh` exit 0, both run in this re-review.
- The fix round changed only docs, so it adds or changes no test file; no test was weakened or deleted. The full suite is deliver's to run.
- Scope: `docs/spec/displays.md` is outside the Issue's Files list, but the change is a one-line removal that round 1 asked for. `ledger.md` is untouched.
- Not checked: the full suite and the owner's hand check on the AW2724HF.
