# 23: kh reads the system-wide focus, so it cannot see koko's prompt field or the sink

**What to build:** Kind: drift. The spec's typing rule (Safety: "only into koko's own prompts, after `kh` confirms the focused AX element is the prompt's text field") and Issue 04's `kh keys text`, `set-value` and `prompt-key` assume that the focused AX element is readable and, with a prompt open, is koko's `AXTextField`. `kh` reads it system-wide (`readFocused`, `e2e/native/kh/Windows.swift:126`: `AXUIElementCreateSystemWide()` → `kAXFocusedUIElementAttribute`). koko's name prompt is a non-activating panel that "takes the keyboard without making koko the active app" (`docs/spec/workspaces.md`), and on the owner's Mac the system-wide read does not report its field.

Evidence, live run 1 (2026-11-24):
- P13 (report `~/Library/Application Support/koko-spaces-e2e/runs/20261124-150939-4c0bbbd/report.md`): "no answer: ⌃⌥⌘N gave koko's New workspace field no focus within 3 s", no facts. So P13's pre-fill, `set-value`, `text` and `prompt-key` were never tried.
- cli-evolution Release gate item 7 (`.scratch/cli-evolution/work/release-gate.md`, 14:54): after ⌃⌥⌘N, `kh windows list --pid <koko>` listed the "New workspace" window, while `kh windows focused` returned the front app's window (`KokoE2EWindow`, window 416037) with `"element": null`.
- P02 (same report): "no answer: kh refused (focus_unreadable): {"combo":"a","focused":null}". The sink is a `KokoE2EWindow`, a window with no focusable view, so the system-wide read finds no focused element and `postVerdict` (`e2e/native/kh/Guard.swift:66`) refuses every `--expect-window` post to it. P02 (does synthetic input reset the HID idle time?) has no answer; the gate saw macOS log `UserIsActive … process:kh` during kh's drags, which suggests it does.

What to decide (owner or design, then test first):
- For the prompt: read the focused element of koko's own app (`AXUIElementCreateApplication(kokoPid)`), or confirm the prompt by its window and field instead of the system-wide focus. First check by hand which read reports the field (not verified).
- For the sink: give `KokoE2EWindow` a focusable view, or let `--expect-window` accept a focused window when no element is focused. Keep the Herdr and T3 Code refusal intact.
- Then run P02 and P13 again.

Until this changes, no scenario can type into a koko prompt (Issues 08, 10, 13 read P13).

**Blocked by:** none

**Status:** resolved

## Comments

- 2026-11-24, fixed in 1dd96bb (on main; asked by the owner in the live-run session): `keys text`, `set-value` and `prompt-key` check koko's own app focus (`readFocused(inApp:)`) before the system-wide one (`promptFocus`); with no focused element the front app's focused window stands in (`effectiveFocus`), and Herdr's window still refuses; `kh windows focused --pid <pid>` adds `appElement`; P13 waits on it and records `systemWideShowsField` for R2 F5. `kh selftest` covers the choice of read; the AX reads themselves are not verified: whether koko's app read names the prompt's field is the first thing the next probe run (P13) shows, and P02 should then post to the sink. Tests: as in Issue 22's comment.

- 2026-11-25, probe run 1c (`~/Library/Application Support/koko-spaces-e2e/runs/20261125-192700-e70246b/report.md`): the prompt half holds live. P13 found koko's field focused with another app in front, `set-value` "probe-a" read back, and no workspace was created. The sink half does not: P02 still refused `focus_unreadable` (`{"combo":"a","focused":null,"pidBundle":null}`). Owner decision: P02 is closed on purpose, because Issue 26 now handles stray input and the run had no false owner-input abort. This Issue is resolved with the sink half not done; open a new Issue if a scenario needs `--expect-window` on a `KokoE2EWindow`.
