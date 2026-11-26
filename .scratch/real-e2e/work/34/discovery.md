# Issue 34 discovery

Kind: drift. koko does what its spec says; the scenario expected the keyboard to follow the send.

## The three questions

1. No. `docs/spec/send-and-hotkeys.md:131` ("The window you type in keeps the hotkeys…") covers a window that
   moves by itself (a drag) and ends: "after a send the keyboard still stays on the display sent from (owner
   answer 5)". `:133`: "When the focused window already is the frontmost one, nothing changes either, so after a
   send to the other display the keyboard stays on the display sent from." `cli.md:203` (send by key): no focus step.
2. `focusedDisplay` moves on an `activated` event (`WorkspaceState+Activated.swift`), on an observation whose
   frontmost tracked shown window is not the one koko holds as focused (`WorkspaceState+Membership.swift`,
   spec :133), on a drop that crosses with the keyboard (`cross`), and on a switch or `focus-display`.
   VS Code's new window was already koko's focused window (the observation handed it over), so after the send
   frontmost == focused and nothing changes.
3. `kh windows focus` (`e2e/native/kh/Windows.swift:282-297`): `AXRaise`, `AXMain = true`, app `AXFrontmost =
   true`, then polls the front app's focused window. For the window already in front none of these changes
   anything, so macOS posts no activation and no focus change: koko sees nothing (live: `#39 observed … effects 0`).

## Files that change

- `e2e/scenarios/fixtures.ts` `focusWindow`: read kh's front window first; when it already is `id` and
  koko's `focusedDisplay` is not `side`, macOS will report nothing, so `koko focus-display <side>` (koko focuses
  that workspace's `lastFocused`, else its lowest-keyed shown member, `focusEffect`, `Switch.swift:366-372`), wait
  until another window is in front of `id`, raise `id` again (an activation that makes it `lastFocused` and gives
  the display the keyboard), then poll as today. A `reassert` would not do: a switch to the workspace already
  shown focuses nothing (`Switch.swift:49-50`) and `sendWindow` sets no `lastFocused`, so ⌃⌥⌘F2 would act on
  `lastFocused`: nil or Herdr (`Zone.swift:16`, `Send.swift:179-187`), not on the window sent.
- `e2e/src/scenarios-test/fakes.ts` fake kh and koko: `apps.newWindow`/`launch` make the new window the front one,
  its workspace's `lastFocused` and koko's focused display its display (the observation hand-over); `kh.focus` of
  the window already in front changes nothing (no event); `kh.focus` of another window brings it in front at once
  and lands the activation (focused display and `lastFocused`) 15 ms later; `focus-display` and a switch that
  changes the shown workspace set `lastFocused` (kept, else the lowest key) and raise it 15 ms later; `send
  --window` and a same-workspace switch set none; `posts` records the window ⌃⌥⌘F-n would act on.
- `e2e/src/scenarios-test/fixtures.test.ts` step-5 test: expects `focus-display <AW>` after the send and the F2
  press acting on VS Code. Plus a step-16-shaped unit test of `focusWindow` alone (Claude sent from the MacBook).

## Plan

1. Fake change → step-5 test red. Commit with the fix.
2. `focusWindow` fix → green; run fixtures.test.ts, scenario-list.test.ts, typecheck.

## Prior art

- `postKey`'s no-window path already uses `reassert` to set the focused display without a key.
- The Issue 33 tests in fixtures.test.ts (`describe("day-01 brings a window …")`) are the shape (FakeRun, `opensOn`).

## Defaults taken

- Fix in `focusWindow`, not in step 5 only: step 16's fallback (`focusWindow(cg, "MB")` after step 15 sent
  Chrome from the AW) has the same shape.
- `koko focus-display`, not `reassert`: `reassert` sets only `focusedDisplay`; it focuses no window when the
  display already shows that workspace, so the key would act on the wrong window (review round 1).
- No change to kh (`Windows.swift`, `kh.ts`): setting `AXMain`/`AXFocused` again on a window already main and
  focused posts no notification either; only an activation of another app first would, with side effects.

## Risks

- `focus-display` focuses the workspace's `lastFocused`, else its lowest-keyed member, which macOS raises over
  `id`; the second `kh.focus(id)` then names `id`. If the raise lands later than the 1 s wait, `id` stays in front,
  koko ends with another window raised, and `postKey`'s front-window check reports it. Not checked live.
- Open for the owner (not a koko bug by the spec): a click on the sent window, already in front, also posts no
  activation, so by hand the keyboard would stay on the display sent from too.
