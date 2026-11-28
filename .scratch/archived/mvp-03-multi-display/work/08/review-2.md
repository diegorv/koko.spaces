VERDICT: APPROVED

Re-review, round 2, of the fixes after `.scratch/mvp-03-multi-display/work/08/review.md` (first committed in 9851f00): `git diff 9851f00..HEAD` (f8e7179, 6265861). Outside `.scratch/` the fixes touch only `docs/spec/persistence-and-recovery.md`, `docs/spec/bar-bridge.md` and one doc comment in `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift`. No code and no test changed.

## Previous findings

| # | Severity | Finding | Status | Evidence |
|---|---|---|---|---|
| 1 | minor | Spec citations point at lines this diff moved | resolved | `persistence-and-recovery.md:13` now cites `WorkspaceState.swift:4-43`, `:82-86`. Line 4 is `package var schemaVersion`, line 43 is `isDeskReassertPending`, and 82-86 are the `Codable` extension and its `CodingKeys`. `persistence-and-recovery.md:21` and `bar-bridge.md:45` cite `RuntimeStateChange.swift:16-30`, which is `runtimeStateChange(to:)` (16-21) plus `persistedPart` (23-30), including `focusedDisplay = nil` at :28. I read all three ranges in the current files. |
| 2 | nit | Doc comment says every caller passes main, which will go stale | resolved | `WorkspaceState+Switch.swift:18-21` no longer has the sentence. What is left is still accurate. The edit removes 4 lines and adds 4, so the specs' `WorkspaceState+Switch.swift:N` citations do not shift (the signature is still at :22, and `build-mode-and-templates.md:128` cites `:22-30`). The Handle comment (`WorkspaceState+Handle.swift:48`) stays at the call site that passes main, which the review allowed. |
| 3 | nit (optional) | No direct FocusedDisplayTests cases for delete or comeback switches | rejection stands | The review marked it optional. Both paths go through `switchDesk`, which sets `focusedDisplay`, and today every caller passes main. Issue 09 makes these paths act on the focused display, so direct cases fit there. |
| 4 | nit | `wip:` commit subject | rejection stands | Deliver squashes the branch, which replaces the subject. |

## Acceptance criteria re-checked

- [met] `activeWorkspace` is gone. Every former call site reads `shownWorkspace(on: main)` or the main display's entry, and `switchTo(_:on:)` replaces `switchTo`, with every caller passing main. — The fixes change only the doc comment on `switchTo(_:on:)` (`WorkspaceState+Switch.swift:18-21`). The signature and body are unchanged, and the callers in `+Handle.swift:49-54` still pass main. `swift build --build-tests` exits 0, and SwitchTests and FocusedDisplayTests pass.
- [met] docs/spec/persistence-and-recovery.md states that `focusedDisplay` is not saved and that a change to it alone writes nothing. — The `:11` and `:19` wording is unchanged. The evidence lines `:13` and `:21` now point at the right ranges (finding 1).
- [not met] Manual check after install (owner, arrangement A; recorded in Comments): the existing smoke suite (setup, desk_check, parking, zones, prompts, race) passes. — The owner runs this on the installed app, and it cannot be run here. The Issue's Comments still do not record it.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 and `scripts/lint.sh` exit 0, both run in this review. `scripts/test-file.sh` exit 0 for `Tests/KokoCoreTests/SwitchTests.swift` and `Tests/KokoCoreTests/FocusedDisplayTests.swift`, the tests of the one source file the fixes touched. The full suite (`swift test`) is deliver's to run.

## Findings

No open or new blocker, major or minor findings.

1. nit — `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:18-21`. To keep the line count, the comment was rewrapped into unusually short lines ("A workspace that does not exist, or a switch" / "before the first launch or on a display" / "that shows nothing, changes nothing."). It is correct, it only reads oddly next to the full-width lines above it, and swift-format accepts it (lint exit 0). No change is needed, since Issue 09 rewrites this comment.

What the fixes could break: they touch no test, so no test was weakened or deleted. They change no code beyond a comment and add no file outside the Issue's records and the two specs that review.md named, so there is no scope creep. The Switch file keeps its line count, so no spec citation into it moved.

## Checks run in this review

- `swift build --build-tests`: exit 0.
- `scripts/lint.sh`: exit 0.
- `scripts/test-file.sh Tests/KokoCoreTests/SwitchTests.swift`: exit 0.
- `scripts/test-file.sh Tests/KokoCoreTests/FocusedDisplayTests.swift`: exit 0.
- Not run: the full suite (deliver runs it) and the owner's manual smoke suite on arrangement A. Multiple displays are covered only by core tests on fixture A.
