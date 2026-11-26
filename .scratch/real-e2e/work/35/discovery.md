# Issue 35 discovery

Kind: harness bug. `kh keys post --expect-window <VS Code>` refused `focus_unreadable`: `readFocused()`
(`e2e/native/kh/Windows.swift:127-133`) read neither the system-wide focused element nor the system-wide focused
app's focused window. The same run's `kh windows focused` (`frontApp()`, `Windows.swift:155-159`, NSWorkspace front
app plus its own app element) did name VS Code's window, or `postKey` (`e2e/scenarios/fixtures.ts:578-579`) would
have thrown before the post. So the CG list plus the NSWorkspace front app is a read that works for VS Code.

## Files that change

- `e2e/native/kh/Guard.swift:51-77`: two pure choices next to `postVerdict` and `effectiveFocus`:
  `manualAccessibilityPid(targetPid:bundle:focused:)` (the app to turn Chromium's AX tree on in: the target's
  pid, only when the first read named no focus, never a protected bundle; T3 Code is Electron) and
  `cgFocus(expected:frontPid:frontBundle:windows:)` (the stand-in: the front app's first on-screen, visible,
  layer-0 window in CG front-to-back order, only when it is the expected window; else nil).
- `e2e/native/kh/Keys.swift:54-90` `keysPost`: read; if nil and the target names a pid (`--pid`, or the CG
  owner of `--expect-window`), set `AXManualAccessibility` once, read again; if still nil and a window is
  expected, `cgFocus` over `cgWindows(onScreenOnly: true)` and `NSWorkspace.frontmostApplication`. The post's JSON
  and the refusal's detail carry `manualAccessibilitySet` and `focusRead` (`"ax"`, `"cg"` or null).
- `e2e/native/kh/Windows.swift:154`: `readCGFocus(expected:)`, `cgFocus` over `cgWindows(onScreenOnly: true)`
  and NSWorkspace's front app (AppKit is imported there, not in Keys.swift).
- `e2e/native/kh/SelfTest.swift:144-169`: rows for both choices and for their verdicts (VS Code stand-in
  allows, Herdr stand-in refuses `protected_focus`, a window not front by any read stays `focus_unreadable`).
- `e2e/src/drivers/kh-types.ts:86` `KhPost` gains the two fields; `kh.ts` unchanged in behaviour (it returns
  kh's JSON). `kh.test.ts`: a press whose reply says the focus came from the CG list returns both fields, and a
  `focus_unreadable` refusal keeps them in `KhRefused.detail`. Fakes that build a `KhPost`
  (`src/scenarios-test/fakes.ts:198`, `src/drivers/wire.test.ts:84`, `kh.test.ts:22`) get the fields.

## Plan

1. Selftest rows for both pure choices (red: they do not exist), then Guard.swift (green). Commit.
2. Keys.swift wiring and JSON fields. `bun run e2e:build` + `kh selftest`. Commit.
3. KhPost type, driver test, fakes. Targeted checks. Commit.

Prior art: `windowsGrab` (`Grab.swift:133-137`) for the `AXManualAccessibility` write and its JSON field;
`effectiveFocus` rows (`SelfTest.swift:163-169`) for the stand-in rows.

## Defaults taken

- "Always, for the target pid", not by catalog tech: kh does not know an app's tech, and a non-Electron app
  just answers the write with an error (`manualAccessibilitySet: false`). The write happens only after a
  first read named nothing, so a readable native app is never written to.
- No wait between the write and the second read: Chromium may build its tree later; the CG stand-in covers it.
- A `--pid` post with no `--expect-window` gets no CG stand-in (there is no expected window): stays unreadable.
- `focusRead` is the one field added beyond the Issue's `manualAccessibilitySet`, so a report tells which read
  let a post through.

## Risks

- NSWorkspace's front app in a short-lived CLI: already relied on by `windows focus` and `windows focused`.
- An Electron helper window (layer 0, on screen) in front of the main one makes the stand-in nil: refused, safe.
- Not checkable here: whether the AX re-read alone works for VS Code; Issue 09's live run tells.
