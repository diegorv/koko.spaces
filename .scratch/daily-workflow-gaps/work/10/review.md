VERDICT: CHANGES_REQUESTED

Review of `git diff main...HEAD` (eef49d4, f7f4ff5, 129ceed, 3bbae62) on branch `issue/10-a-closed-chrome-window-leaves-its-workspace`.

## Acceptance criteria

- [met] Test first: a core or Engine test with a window whose CG id stays listed but whose app no longer has it (the signal found above) fails before the fix and passes after it; the window leaves its workspace and its placements. — `ObservedTests."a window its app no longer lists, kept off screen by CoreGraphics, leaves its workspace while a parked one of the app stays"` (Tests/KokoCoreTests/ObservedTests.swift:205-238) lists window 32 in `alsoListed`, off screen, and leaves it out of Chrome's answer. It expects the window untracked, workspace 2's members and placements empty, and `lastFocused` nil. I built a copy of HEAD with the new `||` clause removed from `goneWindows`: that test fails 4 expectations (lines 232, 235, 236, 237). With the clause in place it passes (ObservedTests 40/40).
- [met] A parked window of the same app is not forgotten. — In the same test, Chrome window 31 is parked at `parkPoint` in workspace 1 and listed off screen by CG (the `offScreen` helper marks every entry off screen), and it stays in Chrome's answer. The test expects `state.windows.keys == [kept]` and `workspaces[0]` unchanged. The rule keeps it because the app lists it (`WorkspaceState+Observed.swift:118-120`). This holds when the parked window's desktop Space is the active one. Finding 1 covers the case where it is not.
- [met] `docs/spec/windows-come-and-go.md` says how a closed window that keeps its CG id is noticed. — docs/spec/windows-come-and-go.md:61 says it is closed when CG lists it off screen while its app answers without it. It also covers the destroyed notification that asks for the scan, why the 2 s id check does not, and the left-alone and parked exemptions. Evidence is at :63.
- [met] The typecheck check and the full suite pass. — I ran `swift build --build-tests` (exit 0, 0 warnings) and `scripts/lint.sh` (exit 0) at the worktree root. The targeted test files all pass (listed under "Checks run"). The full suite is deliver's to run.
- [not met] Manual check after install (agent on the owner's Mac, recorded in Comments): a Chrome window closed with its close button, with ⌘W, and Chrome's last window, each leave `koko state` within two scans; a parked Chrome window in a hidden workspace stays. — Not done: the Issue's Comments have no record. This check runs after install, which is deliver's step. It does not hold the verdict back on its own.

## Findings

1. **blocker**: Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:118-120. The new rule ("off screen in CG and left out of the app's answer, not left alone, means closed") also matches every window on a macOS Space that is not the active one. That includes the desktop Space you leave when a window goes native fullscreen. So koko now forgets windows that are still open.
   - **Measured during this review on the owner's Mac** with two TextEdit documents. With 382845 put into native fullscreen through `AXFullScreen`, 382768 stayed on the desktop Space. It was not minimized or hidden. CG listed 382768 with no `kCGWindowIsOnscreen` key, and TextEdit's `AXWindows` left it out (it listed `[382845, 382852]`). This is exactly the signal the branch treats as closed. After exiting fullscreen, 382768 was back on screen and in AX.
   - **Primary source:** AeroSpace (references/AeroSpace, 6ed6af62) names the same AX behavior. `Sources/AppBundle/tree/tombstones.swift:8` reads `case invisible // Invisible macOS Spaces AND Background tabs`. `Sources/AppBundle/tree/MacApp.swift:346-365` keeps a window that is missing from `AXWindows` as `.invisible`, not dead, as long as its kept AX element still resolves (`containingNativeWindowId() != nil`). discovery.md says "AeroSpace trusts the AX answer alone ... so it already treats this case as closed". That does not match this source.
   - **Consequence:** native fullscreen is a supported path (the spec's left-alone windows). Going fullscreen is a daily action: a video, or an app's green button. When you go fullscreen on a display, the next scan forgets every managed window on that display's desktop Space, other windows of the same app included (measured). Per AeroSpace's comment, other apps' windows are likely forgotten too, but I did not measure that. Forgotten means:
     - Shown members lose their zones.
     - Parked members of hidden workspaces lose their workspace.
     - When you come back, the shown windows rejoin as new free members, and the parked ones (on no display) are rescued onto the shown workspace. The desk collapses into one workspace.

     On main these windows were kept, because CG still lists them. The branch records this as an unchecked Open point (docs/spec/windows-come-and-go.md:176). It is now measured, and it is a regression.
   - **Fix:** do not infer "closed" from the AX omission plus off screen. Use a signal that only a closed window gives. Two options:
     - The `kAXUIElementDestroyedNotification` that koko already subscribes to and that Chrome posts, per discovery. Carry the destroyed CG ids into the Observation, and treat a tracked window as gone when its id was destroyed and the app no longer lists it.
     - AeroSpace's check: a kept element whose `_AXUIElementGetWindow` fails is dead.

     Add a core test: "a window CG lists off screen and its app leaves out, while it is on an inactive Space (no destroyed signal), keeps its membership and placement". Also add one for a parked window in that case. Then update the spec's rule and remove the Open point.

2. **minor**: docs/spec/windows-come-and-go.md:87, :166 (and :153, plus other specs that cite this file, such as docs/spec/displays.md:55). The diff adds about 12 lines above the tab-swap block in `WorkspaceState+Observed.swift`, so the cited `:146-182` is now `:158-194`, and `:122-131` and `:143-160` have moved too. Only the edited section's evidence (:63) was updated. Fix: update the line references in this file, at least, to the current lines.

3. **minor**: Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:118-120 and ADR-0004. Background native tabs are also off screen and missing from AX (AeroSpace tombstones.swift:8). With this rule, a tab switch whose old tab id stays listed now counts as one gone window, and it pairs as a tab swap (key re-bound) or as a close. On main the old id was kept. This changes "A native-tab switch keeps the window's membership" (windows-come-and-go.md:81-87), but no test and no spec text covers it. Fix: whichever signal finding 1 settles on, add an ObservedTests case where the old tab id stays listed off screen, and say in the tab-swap section what happens.

4. **nit**: Sources/KokoCore/Events/WindowListEntry.swift:8-11 and docs/spec/windows-come-and-go.md:61 say a parked window is on screen in CG because of its one-point sliver. Nobody measured that, and the rule does not depend on it: a parked window stays because its app lists it. Fix: measure it, or drop the claim and keep "its app lists it".

## Checks run (worktree root)

- `swift package resolve`: exit 0.
- `swift build --build-tests`: exit 0, 0 warnings in the log.
- `scripts/lint.sh`: exit 0.
- `scripts/test-file.sh`, each read from its own exit status:
  - Tests/KokoCoreTests/ObservedTests.swift: 40/40.
  - Tests/KokoPlatformTests/WindowListReaderTests.swift: 3/3.
  - Tests/KokoCoreTests/RelaunchTests.swift: 21/21.
  - Tests/KokoCoreTests/RescueTests.swift: 9/9.
  - Tests/KokoCoreTests/RandomSequenceTests.swift: 4/4.
  - Tests/KokoCoreTests/CrossingDisplaysTests.swift: 22/22.

  The test verdict rests on these six files: the two files the diff changes, plus the suites that drive `observe` (the code the diff changes).
- Test-first check: I built a copy of HEAD in the scratchpad with the new clause removed. ObservedTests fails only the new closed-window test, which shows it reproduces the bug. The left-alone test passes on both builds, as expected, since it guards the exemption. The build report says it fails when the exemption is removed; I did not re-check that.
- Probes on the owner's Mac (read-only CG/AX dumps, plus a TextEdit that was not running before, quit afterwards without saving):
  - Native fullscreen: see finding 1.
  - Hidden app: TextEdit's window stays in `AXWindows` and is off screen in CG.
  - Minimized: TextEdit's window stays in `AXWindows`, minimized, and off screen in CG.

  So the left-alone exemption is not needed for TextEdit in those two cases, and the rule does not misfire there. I did not touch Herdr, T3 Code or koko.

## Scope

No scope creep. The changes stay in the list window, the gone rule, their tests and the one spec section, plus an Open point. discovery.md is the workflow's own record.

## Resolution

1. **Fixed** (blocker) in 3392e6f (core rule and tests) and f88e4cf (platform). A tracked window that CoreGraphics still lists is gone only when its app posted `kAXUIElementDestroyedNotification` for it **and** its app's answer leaves it out (`Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:106-121`). Leaving a window out of the answer is no longer enough on its own, so windows on an inactive Space and background tabs are kept, as they were on main. How it is wired:
   - `Observation.destroyedWindows` carries the ids.
   - The watcher reports `.windowDestroyed(windowID:)`. A destroyed element no longer gives its id, so the watcher looks it up among the watched elements with `CFEqual` (`AccessibilityWatcher.swift:112-121`).
   - The triggers note the id in `LiveWindowSystem` before they ask for a scan. The window system keeps each id while CoreGraphics lists it (`LiveWindowSystem.swift:31`, `:70-73`).

   I measured the lookup on the owner's Mac with a TextEdit document (TextEdit was not running before, and I quit it afterwards). On the destroyed notification, `_AXUIElementGetWindow` on the callback element returned -25201 (kAXErrorIllegalArgument). The element was `CFEqual` to the one registered for window 382923. I did not use AeroSpace's check that a kept element no longer resolves: AeroSpace itself treats that state as "closed OR locked screen" (`tombstones.swift:7`) and needs extra defences for it.

   New core tests:
   - `a window its app said was destroyed and no longer lists leaves its workspace while CoreGraphics still lists it, and a parked one of the app stays`. Before the rule change it failed 4 expectations; with the change it passes.
   - `a shown window and a parked one that CoreGraphics lists and their app leaves out, with no destroyed notification, as on an inactive Space, keep their membership and placement`.
   - `a destroyed window its app still lists keeps its membership and placement`.

   The spec rule is rewritten and the Open point is removed in 2b3f0a8.

   Because of the new rule, the on-screen flag (f7f4ff5) had no reader left. I reverted it in 3488af0.
2. **Fixed** (minor) in 2b3f0a8. Every docs reference to `WorkspaceState+Observed.swift` was remapped from main's line numbers to the current ones through a line diff of the file. For example, the tab-swap block `:146-182` is now `:157-193`. The same was done for the other changed files: `Observation.swift`, `AccessibilityWatcher.swift`, `LiveObservationTriggers.swift` and `LiveWindowSystem.swift`. A reference that was already stale on main stays as stale as it was. One example is `:189-192` in "An app that quits", which did not point at `forgetWindow` on main either.
3. **Fixed** (minor) in 3392e6f (test) and 2b3f0a8 (spec). With the destroyed signal, a background tab whose id stays listed is not gone, as on main. The new test `a tab switch whose old tab id stays listed, with no destroyed notification, keeps the old window and the new tab joins as a new window` covers this. The "A native-tab switch keeps the window's membership" section now says so. It also says that a closed tab (destroyed) is gone and pairs by the swap rule. ADR-0004 needs no change: it keys windows by CoreGraphics id, and the lookup compares elements with `CFEqual` without hashing them.
4. **Fixed** (nit) in 3488af0 and 2b3f0a8. The unmeasured claim went away with the on-screen flag. The spec now says only that a parked window stays because its app lists it and never said it was destroyed.

Targeted checks after the fixes (worktree root, each read from its own exit status):
- `swift build --build-tests`: exit 0.
- `scripts/lint.sh`: exit 0.
- `scripts/test-file.sh`:
  - ObservedTests: 42/42.
  - WindowListReaderTests: 2/2.
  - RelaunchTests: 21/21.
  - RescueTests: 9/9.
  - RandomSequenceTests: 4/4.
  - CrossingDisplaysTests: 22/22.
  - EngineObservingTests: 10/10.
  - EngineRandomSequenceTests: 3/3.

Not verified:
- The watcher, trigger and window-system changes have no automated test.
- Chrome posting the destroyed notification for its last window comes from discovery. I did not re-check it with this build, and the hand check after install is still open.
- One gap remains. If Chrome still lists the window when the scan that the notification asks for runs, the window goes only at the next scan that something else triggers.
