# Issue 18 discovery: ⌘Tab to a parked window with the other display focused

Base: main at 16710cc. The core is right (`activate` branch 4 switches `targetDisplay`); the event reaching it is wrong.

## Cause (platform event order)

A passive probe (AX observers for every regular app plus NSWorkspace activations, moving nothing; run on 2026-11-22 during another session's smoke run, then once for Finder → another app) showed:

- An activation from one regular app to another (Calculator → TextEdit) posts only `didActivateApplication`: the activated app posts no `AXFocusedWindowChanged` when its focused window stays the same.
- Finder, when it loses the focus, posts `AXFocusedWindowChanged` and `AXMainWindowChanged` with no window (id 0), about 10-50 ms after the next app's `didActivateApplication`.

So in the Issue's step 3 the triggers are: `appActivated(TextEdit)` → `requestScan(thenActivate: TextEdit)`, then Finder's `focusChanged(nil)` → `send(.activated(Finder, nil))` and `requestScan(thenActivate: Finder)`. The second request overwrites the one pending pid (`Engine.activationAfterScan`), so the scan sends `.activated(pid: Finder, focusedWindow: <TextEdit's window>)` (`Engine+Observing.swift:30-33`): no tracked window matches that pair, so `activate` only clears the focused window. TextEdit's activation is lost. With the MacBook focused, koko was in front: koko is not watched, so nothing overwrites the request, and it works. It fails whenever the app left behind posts a late focus change, not only with the AW focused (the Issue's "activate alone" variant fails the same way). The pointer click, `followComebacks` and the park-point rule play no part.

## Files that change

- `Sources/KokoCore/Events/Observation.swift:10-11,23,30`: new `frontmostPID: Int32?`, the app whose focused window `frontmostWindow` is.
- `Sources/KokoPlatform/WindowSystem/LiveWindowSystem.swift:55-58,126-139`: reads the frontmost app once and fills both.
- `Sources/KokoPlatform/Engine/Engine+Observing.swift:8-33`: the post-scan activation names `observation.frontmostPID ?? pid`; doc comment says why. `Engine.swift:85-86` doc.
- `Tests/KokoPlatformTests/Support/FakeWindowSystem.swift:26,92-94`: `frontmostPID` is the owner of `frontmostWindow` in the table.
- `Tests/KokoPlatformTests/EngineEveryDisplayTests.swift`: the SW-20 test.
- `docs/spec/switching-and-show-all.md:137-143`: the rule, its evidence and the platform event order.

## Plan

1. Engine test first, fixture A: TextEdit 11 and Calculator 12 in Workspace 1, Finder 21 on the AW in Workspace 2, the MacBook switched to the empty Workspace 3. Rows: Finder activated on the AW and clicked (expect Workspace 1 on the AW), Finder activated with no focused window (expect it on the MacBook), koko in front (expect it on the MacBook). Step 3 sends what the platform sends: `requestScan(thenActivate: TextEdit)`, then for Finder rows `.activated(Finder, nil)` and `requestScan(thenActivate: Finder)`, for the koko row TextEdit's own focus change. See it fail. Commit.
2. `frontmostPID` in Observation, live window system, fake, Engine. Green. Commit.
3. Spec. Targeted checks. Commit.

## Prior art

`EngineEveryDisplayTests.launchedEngine`, `withAHiddenWorkspace`; `EngineObservingTests` "an activation asked with a scan reaches the core after the observation…" (send + `finish()` + `run()` to drain the loop).

## Defaults taken

- The app front at the scan wins over the one that asked (latest intent wins, SW-12); AeroSpace does the same (it reads the native focused window of `frontmostApplication` on each refresh, `getNativeFocusedWindow.swift`). With no frontmost app, the asking pid is kept with no window, as before.
- The live window system now reports koko's pid when koko is in front (no window): `activate` treats it as an untracked app, as before.
- The manual check after install is not run here: it needs this build installed, which is deliver's step.

## Risks

- The fake derives `frontmostPID` from its table; the random Engine run always sets the front window to one of the activated app's windows, so its sequences keep their meaning.
