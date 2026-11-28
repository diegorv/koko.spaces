VERDICT: CHANGES_REQUESTED

## Acceptance criteria

The Issue has no `- [ ]` checklist, so there are no criterion lines. I reviewed the branch against the Issue's instructions instead: answer the three questions from the code and the spec, classify the failure, then fix it test-first (drift or harness), or record a koko bug and stop.

- **The three questions and the classification as drift:** I agree. I checked the answers in `discovery.md` against `docs/spec/send-and-hotkeys.md:131,133,167`, `WorkspaceState+Send.swift:75-88` (`sendWindow` has no focus step), `WorkspaceState+Observed.swift:716-724` (no hand-over when the front window already is `focusedWindow`) and `e2e/native/kh/Windows.swift:282-297`.
- **The fix makes day-01 step 5 work:** not met. See finding 1.

## Findings

1. **blocker**, `e2e/scenarios/fixtures.ts:594` (and the doc comment at `:583-589`). The re-assert sets the focused display to the AW, but it does not make VS Code koko's front window there, so step 5's ⌃⌥⌘F2 still does not snap VS Code. Trace through the code:
   - `koko send --window` (`sendWindow`, `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:75-88`) sets no `lastFocused` on the target workspace. `moveMember` (`WorkspaceState+Membership.swift:58`) clears the source's `lastFocused`. `Send.swift:66`, which `discovery.md` cites, belongs to the show-all keyboard send, not to `sendWindow`.
   - `reassert` runs `koko switch 3 --display <AW>`, and the AW already shows workspace 3. `switchDesk` (`WorkspaceState+Switch.swift:49-50`) then sets `focusedDisplay` and returns `(reassertEveryDisplay(), [])`. That is no focus effect at all, so the comment's "focuses its workspace's most recently focused member: after a send, the window sent" is wrong on both counts.
   - No later observation fixes it. VS Code already is `focusedWindow`, so `takeFrontmostFocus` (`WorkspaceState+Observed.swift:719`) returns early.
   - ⌃⌥⌘F2 (`putFrontWindowInZone`, `WorkspaceState+Zone.swift:16`) acts on `frontWindow(on: AW)`, which is workspace 3's `lastFocused` (`Send.swift:179-187`). That is nil after step 4's CLI send of Herdr, so nothing happens. If it is Herdr, Herdr gets snapped to the right half instead.
   - `postKey`'s check at `fixtures.ts:578-579` still passes because it compares macOS's front window, not koko's. Live, step 5 would get past `focusWindow` and then fail `day01.c7 vscode-right-half`, or move Herdr.
   - The core's own test of this sequence, `Tests/KokoCoreTests/WorkspaceScopedEventsTests.swift:44-46`, needs an `.activated` between `.sendWindow` and `.putFrontWindowInZone`.
   - Step 16's fallback (`day-01…scenario.ts:1004`, after step 15's CLI send of Chrome to Ai) has the same shape and the same defect on the MacBook.
   - **Fix:** after a send, give koko an event that names the window. One way is `koko focus-display <side>` (`focusEffect`, `Switch.swift:366-372`), which focuses the workspace's `lastFocused` or its lowest-key shown member and sets `lastFocused` (`Send.swift:208`). Then call `kh.focus(id)` again, so an activation of `id` follows when another window was raised. Another way is to focus a different app's window first, then `id` (the Issue's own suggestion). Correct the doc comment and `discovery.md`'s "Defaults taken" and "Risks" to match.
2. **major**, `e2e/src/scenarios-test/fakes.ts:363-369` and `:181-186`. The fake cannot catch finding 1:
   - Its `switch --display` sets only `focusedDisplay`.
   - Its `press` records only `<combo> on <display>`, never the window koko would act on.
   - It keeps no per-workspace `lastFocused`.

   So the step-5 test (`fixtures.test.ts:203-210`) and the new unit test (`fixtures.test.ts:141-157`) pass while the live sequence still snaps the wrong window or none. **Fix:** model koko's front window per workspace in the fake. Set it on `kh.focus` of a window not in front (an activation), on `focus-display`, and on a switch that changes `shown`; leave it alone on `send --window` and on a switch to the workspace already shown. Record it in `posts` (`<combo> on <display> for <window>`). Then assert in the step-5 and step-16 tests that ⌃⌥⌘F2 acts on the window sent.
3. **minor**, `e2e/src/scenarios-test/fixtures.test.ts:153-156`. The "and only then" half cannot fail if the `inFront &&` guard in `focusWindow` is removed. The fake's `kh.focus` of a window not in front sets `focusedDisplay` synchronously, so the follow-up `koko.state()` check already sees the AW and no re-assert runs either way. Live, the activation comes later, so without the guard the harness would re-assert almost every time. **Fix:** this test depends on the fix for finding 1. If the guard stays, make the fake's activation land after a clock delay (as `ensureArmed`'s pending activation does) so the guard is what keeps the mutation list at one.

4. **nit**, `.scratch/real-e2e/issues/34-after-koko-send-focusing-vs-code-on-the-aw-leaves-the-macbook-focused.md`. `relay review-lint` fails on this review with `relay: no acceptance criteria in .scratch/real-e2e/issues/34-after-koko-send-focusing-vs-code-on-the-aw-leaves-the-macbook-focused.md` (exit 1), because the Issue has no `- [ ]` checklist. **Fix:** for deliver to note. The main session may add criteria to the Issue; a review cannot.

## Checks run in this review

- `bun test src/scenarios-test/fixtures.test.ts src/scenarios-test/scenario-list.test.ts src/safety/seed.test.ts src/safety/harness-01.test.ts src/safety/session.test.ts` (in `e2e/`): 35 pass, 0 fail, exit 0. These are the changed test file and every test file that imports the changed fakes or `scenarios/fixtures.ts`. My test verdict rests on these five files. They pass, but finding 2 explains why passing does not show the fix works.
- `bun run typecheck` (in `e2e/`): exit 0.
- `swift build --build-tests && scripts/lint.sh`: exit 0.
- The runner stopped no command at its bound.
- The full suite was not run; it is deliver's.
- The live run (day-01 steps 5–24) needs the owner's two-display desk and was not run.

## Resolution

1. blocker, fixed in 65424c01: `focusWindow` now calls `koko focus-display <side>` when the window is already in front and the display is wrong, waits until another window is in front of it, and raises it again, so an activation names it and koko makes it the workspace's front window. The doc comment and `discovery.md` (files, defaults, risks) are corrected. Step 16's fallback uses the same function.
2. major, fixed in 65424c01: the fake keeps a front window per workspace (set on activation, on `focus-display` and on a switch that changes the shown workspace; not on `send --window` or a same-workspace switch). `posts` records it (`<combo> on <display> for <windowID|none>`). The step-5 test and a step-16-shaped unit test assert that the zone key acts on the window sent. Mutation checks: replacing the hand-over with the old `reassert` fails both tests.
3. minor, fixed in 65424c01: the fake's `kh.focus` activation lands 15 ms later on the clock. Removing the `inFront &&` guard now fails both tests (checked by mutation).
4. nit, not changed here: for deliver to note, as the review says (the Issue file belongs to the main session).
