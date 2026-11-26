# 35: kh cannot read the focus of an Electron window, so a key to VS Code is refused

**What to build:** Kind: harness bug. Found by live run 2, run 5 (Issue 09): `~/Library/Application Support/koko-spaces-e2e/runs/20261126-004411-a0be800/report.md`, git a0be800 (Issues 32 and 34 merged), verdict FAIL in 35.5 s. build-01 had only its planned CHECK. Issue 34's hand-over now works (focus reached the AW), and Issue 32's teardown quit the suite's VS Code ("the apps the suite launched: 1 quit, 2 already gone").

Day-01 step 5 then failed at the zone key: `postKey(t, desk, "ctrl+alt+cmd+f2", { side: "AW", window: <VS Code> })` → `kh keys post … --expect-window <id>` refused `focus_unreadable` with `{"combo":"ctrl+alt+cmd+f2","focused":null,"pidBundle":null}`. That is `postVerdict`'s `guard let focused` (`e2e/native/kh/Guard.swift:66`): neither the focused element nor the front app's focused window could be read (`effectiveFocus`).

Likely cause, not verified: VS Code is an Electron app. Chromium exposes its AX tree only after the client sets `AXManualAccessibility` (or `AXEnhancedUserInterface`) on the app element. `kh windows grab --electron` does this (`Grab.swift:136`), but the focus read before a post does not. So the AX focus attributes of VS Code read as nothing. The same can hit every Electron app in the catalog (VS Code, GitHub Desktop, Claude, ChatGPT, Todoist, WhatsApp).

Change (test first: `kh selftest` for the pure choice, `kh.test.ts` for the driver):
1. Before reading the focus for a post to a window or pid whose app is Electron (or always, for the target pid), set `AXManualAccessibility` on that app's element once per kh call. Report in the post's JSON that it was set (as `grab` does with `manualAccessibilitySet`). Read the focus again.
2. If the focus is still unreadable, but the expected window is the front app's main and front window by CG order and pid (`kh windows list`), let that stand in as the focused window. This is the same rule as `effectiveFocus`, using the CG list instead of AX. Herdr and T3 Code are still refused by bundle as now.
3. Keep `focus_unreadable` for a window that is not front by any read.

Then Issue 09 runs again.

**Files:** e2e/native/kh/Guard.swift, e2e/native/kh/Windows.swift, e2e/native/kh/Keys.swift, e2e/native/kh/SelfTest.swift, e2e/src/drivers/kh.ts, e2e/src/drivers/kh.test.ts

**Blocked by:** none

**Status:** ready-for-agent

## Comments
