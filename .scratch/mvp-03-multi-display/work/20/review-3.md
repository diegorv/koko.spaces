VERDICT: APPROVED

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | minor | resolved | `open_window` now runs the title filter on `(launched and spec.get("blank")) or len(new) > 1` (`scripts/smoke/kk.py:412`). When the smoke launches Chrome (`DOC, FREE = "Terminal", "Google Chrome"`, `setup.py:17`; `displays.py:213`), a single new window is recorded only if its AX title (`ax.swift:51-52`) holds `about:blank`; otherwise the check fails naming the app and nothing is recorded (`kk.py:415-418`). A restored owner window alone is no longer taken as the smoke's. Apps without `blank` keep the old path (filter only with several new windows, and then fail, since `blank and …` is falsy). The docstring (`kk.py:383-387`) matches the code. |
| 2 | nit | resolved | The `APPS` comment (`kk.py:38-46`) is rewrapped; every line of it is now at most 78 characters, the width of the lines around it. |
| 3 | nit | resolved | After the 2 s re-read, `if not new:` fails `check(False, f"the new {app} window is still open 2 s after it showed")` and returns None before any `new[0]` (`kk.py:409-411`), so no IndexError and no record. The label names the app. |

## Acceptance criteria re-checked

- [met] No smoke check opens, drives or quits Calculator or TextEdit (`grep -n "Calculator\|TextEdit" scripts/smoke` finds nothing but a comment saying why). — The only match is still the `APPS` comment the fix rewrapped (`kk.py:43-46`), which says why both are left out; the fix adds no use of either.
- [met] `setup` records what it launched and opened, and `teardown` closes only those windows and quits only those apps. A run started with Herdr, T3 Code and Chrome already open leaves all three running with their windows. — The fix only narrows what gets recorded: a launched Chrome's lone restored window is no longer recorded, and a vanished window records nothing. `release` (`kk.py:434-457`) is unchanged and still needs the recorded pid. Herdr and T3 Code are not in `APPS`; a running Chrome gives `launched` False, so it is never quit. Read from the code; the run itself is the manual check below.
- [met] Every check's labels name the app they drove. — Both labels the fix touches or adds name the app: `kk.py:410` ("the new {app} window is still open…") and `kk.py:416` ("one new {app} window opens, or one titled …").
- [not met] Manual check (agent on the owner's Mac, arrangement A; recorded in Comments): `scripts/smoke.sh` setup, desk_check, parking, zones, inset, prompts main and other, race main and other, and displays pass, then teardown, with Herdr and T3 Code still running afterwards. — Still not run: the Issue's `## Comments` section is empty, and the fix report says so. I did not run it (it moves windows, presses keys and rearranges displays on the owner's Mac). As in the earlier rounds this does not hold back the verdict by itself; deliver reports it.
- [met] `python3 -m py_compile` passes on every changed script, and the typecheck check and the full suite pass. — Run here in the worktree: `python3 -m py_compile scripts/smoke/*.py` exit 0, `swift build --build-tests` exit 0, `scripts/lint.sh` exit 0. The branch (`git diff main...HEAD`) changes no Swift source or test and nothing under `scripts/smoke` has tests, so there are no targeted test files. The full suite is deliver's to run.

## Findings

None open or new.

## Other checks

- Fix diff (`git diff 2ddd5d7..HEAD`): only `scripts/smoke/kk.py` (12 added, 7 deleted) and the Resolution section of `review-2.md`. No scope creep, no test weakened or deleted (there are none for these scripts).
- Regressions: none found. `open_window`'s callers (`setup.py:39-49,67`, `displays.py:76`) already handle a None return. The stricter filter only changes behavior for a launched app with a `blank`, which is Chrome alone.
- Worktree clean before writing this file (`git status --short` empty).

Not verified: nothing ran against koko on the real Mac, in particular that a freshly launched Chrome's about:blank window carries `about:blank` in its AX title. If it does not, setup now fails the Chrome check whenever it launches Chrome, where before it recorded the single window; that would show up as a labelled FAIL, not a wrong close.
