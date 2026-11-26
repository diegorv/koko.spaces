VERDICT: APPROVED

## Previous findings

| # | Severity | Status | Evidence |
|---|---|---|---|
| 1 | major | resolved | `git diff 132dc2a4..HEAD -- e2e` changes only `e2e/src/probe/probe-bodies.test.ts`. In `run1dDesk`'s `open`, ChatGPT's titled 1920×30 strip has no end time now (`add(…, t).strip = true`). It is pushed before the main window, so `windows` lists it first, and `setFrame` returns its frame unchanged. A new direct `mainWindow` test lists the strip first, adds a larger untitled window and changes the main window's id after the first read. It expects id 4, and null for an untitled window alone. I ran my own mutation on a scratchpad copy of `e2e/src`, with `mainWindow`'s filter and reduce replaced by `.find((w) => w.layer === 0) ?? null`. `bun test src/probe/probe-bodies.test.ts` exits 1, with 10 pass and 3 fail: P10, P09 and the `mainWindow` test. No existing test or assertion was removed or weakened. |
| 2 | minor (owner-only) | rejection stands | Whether the real strip has an AX title and is smaller than the main window needs the owner's live run. No agent can run it. The fix step recorded this under `## Resolution`. |
| 3 | nit | rejection stands | The Issue file still has no `- [ ]` lines. This is a format note for later Issues and needs no code change. |

## Acceptance criteria

## Checks run in this re-review (each read from its own exit status)

- `bun run typecheck` in `e2e` (bound 300 s): exit 0
- `bun test src/probe/probe-bodies.test.ts src/probe/probe.test.ts` in `e2e` (bound 300 s): exit 0, 21 pass, 0 fail
- The mutation run above, on the scratchpad copy (bound 300 s): exit 1, 3 fail, as intended

The fixes changed no Swift, driver or probe source code, so I did not run the Swift build, the lint, `kh selftest` or `kh.test.ts` again. The review that came before ran them at the same source. The runner stopped no command at its bound. The full suite is for deliver to run. The owner still has to run `E2E_LIVE=1 bun run e2e:probe` live and commit the regenerated `probed.md` and `app-catalog.probed.ts`. This is item 7 of the Issue.

## Findings

1. minor, `e2e/src/probe/probe-bodies.test.ts:109`: the fake gives the 1920×30 strip to ChatGPT only. Run 1d showed the same strip for Todoist. Both apps go through the same `mainWindow` rule, and the direct test covers that rule, so nothing is left untested. If the fake is ever extended to Todoist, give it the same strip.
2. nit, `.scratch/real-e2e/issues/28-probes-p07-p09-p10-and-p14-misread-the-desk-after-the-owners-chrome.md:18`: the Issue has no `- [ ]` criteria, so the checklist above is empty, and `relay review-lint` on this file prints `relay: no acceptance criteria in .scratch/real-e2e/issues/28-probes-p07-p09-p10-and-p14-misread-the-desk-after-the-owners-chrome.md` (exit 1). I checked the Issue's numbered items against the fixes: only item 3 (P10's wrong-window read), item 4 (P09 ChatGPT) and the test rule are touched, and finding 1 above now covers them. Fix: none for delivery. Later Issues should list their criteria as `- [ ]` lines.

## Resolution

- Finding 1 (minor): rejected, no change. Its fix only applies "if the fake is ever extended to Todoist", and it is not: every `run1dDesk` test (P09, P10, P07) keeps Todoist among the owner's running apps, so the fake never launches it and never calls `open` for it. A Todoist strip there would be code no test reaches. The review also says the direct `mainWindow` test covers the rule both apps go through. Whoever makes the fake launch Todoist should give it the strip then.
- not fixed (nit): the Issue has no `- [ ]` criteria, so the checklist above is empty, and `relay review-lint` on this file prints `relay: no acceptance criteria in .scratch/real-e2e/issues/28-probes-p07-p09-p10-and-p14-misread-the-desk-after-the-owners-chrome.md` (exit 1). Fix: none for delivery. Later Issues should list their criteria as `- [ ]` lines.
