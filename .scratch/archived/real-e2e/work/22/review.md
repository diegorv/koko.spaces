VERDICT: APPROVED

## Acceptance criteria

## What the Issue asks, read as criteria

The Issue file has no `- [ ]` checklist (see finding 1), so this review checks the branch against the Issue's "What to decide and change" section and the 2026-11-25 comment's "Remaining work":

- Move half (`windowFollows` judged with a step of slack): met on main in 6277a4f, and it held in probe run 1c per the Issue's comment. The branch leaves it alone (`DragPlan.swift` diff touches only lines after `edgeResized`).
- "Give an edge drag more time before `no_resize`": not done. The owner's 2026-11-25 comment replaces it. Window 1's frame did not move at all over steps 1–3, so more time would not have helped, and the remaining work names other steps.
- "Find why an edge drag 2 pt inside window 1's right edge resizes nothing": the cause is a hypothesis, not a confirmed finding. A press at 716 is 2 pt outside window 2's left edge, which sits in front, and that is inside koko's own 6 pt `resizeMargin` (`Sources/KokoCore/Drag/DragTuning.swift:22`, `WindowUnderCursor.swift:20-24`). Confirming it needs a live drag on the owner's Mac, so it is owner-only.
- "Record window 2's frame in the drag timeline too": met. `Mouse.swift:136` adds `near` to every edge-drag step, `Mouse.swift:151` adds `nearStart` to `no_resize`, and `kh-types.ts:69` adds the optional `near` field.
- "Choose the grab point for an edge drag from that": met by another route. The grab point stays 2 pt inside. P14 now focuses window 1 before each drag (`p14-drag-pacing-near-divider.ts:19-22,61`), and kh refuses `neighbour_in_front` before posting any event (`Mouse.swift:72-81`). The Issue's "for example" list allows this, and the discovery file records why ("Defaults taken").
- "Keep the real refusal: a drag that grabbed nothing still refuses `no_resize`": met. `Mouse.swift:150-151` is unchanged apart from the added `nearStart` detail, and the `edgeResized` selftest rows still pass.
- "Test first in `kh selftest`, `kh.test.ts` and the P14 probe test": mostly met. There are 7 new selftest rows (`SelfTest.swift:243-258`, built from run 1c's P14 geometry), and they run through the compiled binary in `kh.test.ts`'s "kh selftest passes through the compiled binary". There is a new P14 test in `probe-bodies.test.ts:82-93`. `kh.test.ts` itself is unchanged, and the `Mouse.swift` wiring has no test (finding 2).
- "Then run P14 and X5 again in a probe run on the owner's Mac": not done. It is owner-only (finding 3).

## Checks run (this review)

All of these ran in the worktree at HEAD 00ba18b8, each under relay's bounded runner. No command hit its bound (no exit 124).

- `swift build --build-tests && scripts/lint.sh` (540 s bound): exit 0.
- `bun run e2e:build` (540 s), which rebuilt kh from the branch's Swift: exit 0.
- `bun run typecheck` (300 s): exit 0.
- `bun test src/drivers/kh.test.ts src/probe/probe-bodies.test.ts src/probe/probe.test.ts` (300 s): exit 0, 25 pass, 0 fail. The compiled-binary selftest ran; it was not skipped.
- The test verdict rests on `e2e/src/drivers/kh.test.ts` (which includes `kh selftest` through the binary built at this HEAD), `e2e/src/probe/probe-bodies.test.ts` and `e2e/src/probe/probe.test.ts`. The full suite was not run: deliver runs it.
- The worktree was clean before this review file was written. The commit subjects carry no `(Issue NN)` suffix.

## Findings

1. minor — `.scratch/real-e2e/issues/22-kh-mouse-drag-gives-up-on-a-window-that-follows-one-step-behind.md` (whole file): the Issue has no `- [ ]` acceptance-criteria lines, so this review's checklist is empty. Deliver's `relay review-ticks` throws `no acceptance criteria in <issue>` on such a file (relay `scripts/relay:284-285`). Fix: the main session adds criteria to the Issue (for example: edge drags record the neighbours' frames; a neighbour in front is refused before any event; `no_resize` still refuses a drag that grabbed nothing; P14 focuses window 1 first; the P14/X5 probe run is a manual check), or deliver resolves the Issue without ticks.
2. minor — `e2e/native/kh/Mouse.swift:70-85,136,151`: the wiring itself has no test. Nothing checks that the refusal is thrown before any mouse event, that `near` is added only on edge drags, or that `nearStart` is added to `no_resize`. The pure parts (`edgeNeighbours`, `neighbourInFront`) are covered by the selftest. The rest needs a live CG list, so a mistake here would first show up in the owner's probe run. Fix (optional): accept this as covered by the probe run, or move the pre-press decision into a pure function that takes the on-screen list and returns the refusal detail, and test that function in the selftest.
3. minor (owner-only) — `e2e/src/probe/probes/p14-drag-pacing-near-divider.ts:19-22`: whether focusing window 1 lets the edge drag resize is unverified. If window 1's own resize area does not reach 2 pt inside its edge on macOS 26, every P14 drag will still refuse `no_resize`. That run would at least carry window 2's frames in `near` and `nearStart`. Fix: run P14 and X5 in the next probe run on the owner's Mac. If they still refuse, move the grab point next (for example, `kh windows grab --kind edge:right`).
4. nit — `e2e/native/kh/Mouse.swift:74`: the comment "the caller focuses the target first, so its own edge takes the press" reads as a fact about callers, but it is a requirement on them. Suggested wording: "the caller should focus the target first".
5. nit — `.scratch/real-e2e/work/22/review.md`: `relay review-lint` fails on this file with `relay: no acceptance criteria in .scratch/real-e2e/issues/22-kh-mouse-drag-gives-up-on-a-window-that-follows-one-step-behind.md` (exit 1). The cause is the Issue's missing checklist (finding 1), not this file's structure. Fix: same as finding 1.

## Resolution

- Finding 1 (minor), rejected for this step: the acceptance criteria are the owner's to set, and the finding offers "deliver resolves the Issue without ticks" as a fix. Deliver adds no criteria; `relay review-ticks` is still run and its error is reported in the Issue comment and the deliver report.
- Finding 2 (minor), resolved by the finding's first option: the wiring is accepted as covered by the owner's probe run. The refusal, `near` and `nearStart` need a live CG window list, and the pure parts (`edgeNeighbours`, `neighbourInFront`) are covered by the selftest. No code change.
- Finding 3 (minor, owner-only), not fixable in this run: P14 and X5 need a probe run on the owner's Mac. It stays a manual check for the owner.
- not fixed (nit): `e2e/native/kh/Mouse.swift:74`: the comment "the caller focuses the target first, so its own edge takes the press" reads as a fact about callers, but it is a requirement on them. Suggested wording: "the caller should focus the target first".
- not fixed (nit): `.scratch/real-e2e/work/22/review.md`: `relay review-lint` fails on this file with `relay: no acceptance criteria in .scratch/real-e2e/issues/22-kh-mouse-drag-gives-up-on-a-window-that-follows-one-step-behind.md` (exit 1). The cause is the Issue's missing checklist (finding 1), not this file's structure. Fix: same as finding 1.
