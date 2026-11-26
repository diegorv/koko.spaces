VERDICT: APPROVED

## Previous findings

| # | Severity | State | Evidence |
|---|----------|-------|----------|
| 1 | minor | rejection stands | The Issue still has numbered "Change" steps and no `- [ ]` lines. A checklist added on the branch now would be ticked by nothing, because neither review can mark criteria that the Issue does not have. Resolving Issue 35 after delivery is the main session's job. |
| 2 | minor | resolved | `postFocus` (`e2e/native/kh/Guard.swift:111-130`) writes only when the first AX read is nil, `postVerdict(..., focused: nil) == .refuse("focus_unreadable")` and `manualAccessibilityPid` names a pid. `postVerdict` (`Guard.swift:50-70`) returns `hid_return_esc`, `not_global`, `protected_pid` and the ctrl+alt+cmd pid usage error before its `guard let focused`, so none of those posts writes. Selftest rows in `SelfTest.swift:236-241` check return to a window, a pid-posted ctrl+alt+cmd combo, a protected pid, a global key and a T3 Code window. The call list in each row has no `write`. |
| 3 | minor | resolved | `Keys.swift:69-70` now says the write shows only as `manualAccessibilitySet` in the post's JSON. No comment in `e2e/native/kh` or `e2e/scenarios/fixtures.ts` still says the run report lists this write. `Grab.swift:135` still says it, but that is grab's own write and the branch did not change it. |
| 4 | minor | resolved | `keysPost` (`Keys.swift:71-74`) now calls only `postFocus`, passing it the live reads. The eleven `postFocusRule` rows script each read and compare the exact call order and result (`"ax,write 600,ax,cg 42 -> cg set=true window=42"` and so on). So the regressions named in the finding would fail a row: a CG read before the re-read, or a CG stand-in labelled "ax". The rows run through the compiled binary in `kh.test.ts` ("kh selftest passes through the compiled binary"), which was not skipped. |
| 5 | nit | still open | `relay review-lint` still fails for the reason finding 1 gives (see finding 1 below). |

## Acceptance criteria re-checked

## What the fixes could have broken

- Behaviour: the old inline code called `manualAccessibilityPid(..., focused: focused)` with no verdict gate. The new code calls it with `focused: nil` only inside `focused == nil`, which is the same thing, plus the new gate. When a write happens, the re-read and the CG stand-in run in the same order as before. A post refused for another reason still reads the CG stand-in (row "return is refused anyway": `ax,cg 42`). That is a read with no side effect, and the refusal code does not change.
- Change item 1 ("set AXManualAccessibility ... once per kh call ... report it in the post's JSON"): still met. The write is a single `if`, and `manualAccessibilitySet` and `focusRead` are in both the success JSON and the refusal detail (`Keys.swift:75`, `:80`, `:99`). The gate narrows when the write happens to posts that an unreadable focus alone would refuse. That fits the Issue's aim, which is to stop exactly those refusals.
- Change items 2 and 3: unchanged in `cgFocus` and `postVerdict`. The rows "not front by any read" and "a pid post with no window has no stand-in" still end with a nil focus, which `postVerdict` refuses as `focus_unreadable`.
- No test was deleted or weakened. The fix diff only adds rows to `SelfTest.swift`. No file outside the Issue's Files list changed in the fix commit, apart from the workflow's own `review.md`.

## Checks run

- `swift build --build-tests && scripts/lint.sh`: exit 0.
- `bun run e2e:build` in `e2e/`: exit 0 ("kh up to date", so the binary is keyed to this HEAD's Swift source hash).
- `bun test src/drivers/kh.test.ts` in `e2e/`: exit 0, 17 pass, 0 fail. This includes the compiled `kh selftest` with the `postFocusRule` rows, and it was not skipped.
- The bounded runner stopped no command (no exit 124). The full suite is deliver's to run.

## Findings

1. nit — `.scratch/real-e2e/work/35/review-2.md`: `relay review-lint` fails with `relay: no acceptance criteria in .scratch/real-e2e/issues/35-kh-cannot-read-the-focus-of-an-electron-window-so-a-key-to-vs-code-is-refused.md`, because the Issue has no `- [ ]` checklist. So the "Acceptance criteria re-checked" block is empty. Fix: none in this file. Deliver should note it, and the main session resolves Issue 35 by hand.

Not verified: the live VS Code post (Issue 09's rerun) is owner-only. Multi-display behaviour of the CG stand-in has not been checked on real displays.
