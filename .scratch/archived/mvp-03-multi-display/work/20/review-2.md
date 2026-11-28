VERDICT: APPROVED

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | major | resolved | `switch_on_main_and_back(label, windows, screen)` now iterates `(app, window_id)` pairs and labels each check `f"{label}: the {app} window, after a switch on …"` (`displays.py:115-116`). Callers pass `("VS Code", moved), ("iTerm", dragged)` in A (`:205`) and `("iTerm", moved)` in B (`:224`). The prompts label names `DOC_APP` (`prompts.py:127-128`). |
| 2 | minor | resolved | `open_window` re-reads the new windows 2 s after the first shows (`kk.py:404-406`); with more than one it keeps those whose AX title holds `spec["blank"]` (`:407-409`, title read by the new `ax window <id> title` case, `ax.swift:51-52`), and with no single match it fails naming the app and records nothing (`:410-413`). Only Chrome has `blank`, so VS Code, Terminal and iTerm fail rather than guess. A narrower gap remains when exactly one window is new (new finding 1). |
| 3 | minor | resolved | Records carry the window owner's `pid` (`kk.py:414`). `release` closes a window only when the probe shows it still owned by that pid and the close returns ok (`:443-444`), and quits a launched app only when that pid is still among the bundle's processes (`:446-447`). Records without `pid` touch nothing (`e.get("pid")` is None). `teardown.py` unpacks the new `(gone, quits)` return and prints closed/left/quit; the only other caller, `displays.py:229`, ignores the return, which is fine. |
| 4 | minor | resolved | `focus` now `check`s "the <app> window <id> has the keyboard" and returns the bool (`kk.py:325-329`). Every ⌃⌥⌘⇧digit send is gated on it: `prompts.py:107-108`, `:121-122`, `displays.py:179-180`. The other callers (`zones.py:25,42`, `inset.py:26`, `prompts.py:126`) press no send after it, and a failed raise now shows up as its own FAIL line. No caller focuses an owner window (race raises through `ax` directly, `race.py:68`). |
| 5 | nit | resolved | `setup.py:20-24` builds `tell application "Finder" to make new Finder window to (POSIX file "<folder>" as alias)`, used at `:46` and `:67`. I compiled the same script with `osacompile` here (exit 0); not run, since it opens a window on the owner's desk. |
| 6 | nit | resolved | `setup.py:7-13` and `race.py:12-19` docstrings are rewrapped to the surrounding width. The fix added one new long line elsewhere (new finding 2). |

## Acceptance criteria re-checked

- [met] No smoke check opens, drives or quits Calculator or TextEdit (`grep -n "Calculator\|TextEdit" scripts/smoke` finds nothing but a comment saying why). — `grep -rn "Calculator\|TextEdit" scripts/smoke scripts/smoke.sh` finds only `kk.py:43`, the `APPS` comment saying why both are no longer used. The fixes add no use of either.
- [met] `setup` records what it launched and opened, and `teardown` closes only those windows and quits only those apps. A run started with Herdr, T3 Code and Chrome already open leaves all three running with their windows. — The fixes tighten this: `release` now also needs the recorded pid to still own the window and, for a quit, to still run (`kk.py:443-447`), and `open_window` refuses to record a window it cannot tell from restored ones when several appear. Herdr and T3 Code are not in `APPS`; a running Chrome gives `launched` False, so it is never quit. Verified by reading the code; the run itself is the manual check below.
- [met] Every check's labels name the app they drove. — The one gap from the first review is closed: `displays.py:116` names the app per window, `prompts.py:128` names `DOC_APP`, and the new focus check names the app from OWNED (`kk.py:327`). The new `open_window` failure label names the app (`kk.py:411`).
- [not met] Manual check (agent on the owner's Mac, arrangement A; recorded in Comments): `scripts/smoke.sh` setup, desk_check, parking, zones, inset, prompts main and other, race main and other, and displays pass, then teardown, with Herdr and T3 Code still running afterwards. — Still not run: the Issue's `## Comments` section is empty, and the fix report says so. I did not run it either (it moves windows, presses keys and rearranges the displays on the owner's Mac). As in the first review and earlier Issues of this feature, this does not hold back the verdict by itself; deliver reports it.
- [met] `python3 -m py_compile` passes on every changed script, and the typecheck check and the full suite pass. — Run here, in the worktree: `python3 -m py_compile scripts/smoke/*.py` exit 0; `swift build --build-tests` exit 0; `scripts/lint.sh` exit 0. The branch changes no Swift source or test, and nothing under `scripts/smoke` has tests, so there are no targeted test files. The full suite is deliver's to run.

## Findings

1. **minor**, `scripts/smoke/kk.py:407`: the title filter runs only when `len(new) > 1`. When the smoke launches Chrome and Chrome restores exactly one owner window while the about:blank one has not yet shown within the 2 s re-read, that single restored window is recorded as the smoke's, driven, and closed by `release`. Finding 2's case is narrowed, not fully closed. Fix: when the app was launched and has a `blank`, apply the title filter whatever the count (`if launched and spec.get("blank") or len(new) > 1:`). Not blocking: it needs the owner's Chrome closed at setup with "Continue where you left off" on, and the about:blank window appearing more than 2 s after a restored one.
2. **nit**, `scripts/smoke/kk.py:43`: the `APPS` comment line the fix extended is now 97 characters against the 75-78 around it, the same kind of unwrapped line finding 6 asked to rewrap. Fix: rewrap the comment.
3. **nit**, `scripts/smoke/kk.py:406`: after the 2 s re-read, `new` can be empty if the window closed or went off screen in those 2 s; `len(new) > 1` is then false and `new[0]` raises IndexError instead of a labelled failed check. Fix: `if not new: check(False, f"a new {app} window opens"); return None` after the re-read.

## Other checks

- `sh -n scripts/smoke.sh` exit 0; `swiftc scripts/smoke/ax.swift` into the scratchpad exit 0; `osacompile` of the Finder `make new Finder window` script exit 0.
- Regressions: none found. `release`'s return type changed from a list to a tuple, and both callers (`teardown.py:7`, `displays.py:229`) match it. `focus` now records a failed check where it used to fail silently; that only adds FAIL lines when the raise really failed. The one timing change (the first send in prompts now sleeps 1.5 s instead of 1.2 s) only lengthens a wait.
- Scope: the fixes touch only `scripts/smoke/*` and the review's own Resolution section; no test was weakened or deleted (there are none for these scripts).
- Worktree clean after the checks (`git status --short` empty).

Not verified: none of the fixed checks ran against koko on the real Mac, in particular the restored-window guard, the `make new Finder window` command and teardown's new output.

## Resolution

1. Fixed: `open_window` applies the title filter when the app was launched and has a `blank`, whatever the count of new windows, so a single restored Chrome window is never recorded. Docstring updated to match.
2. Fixed: the `APPS` comment is rewrapped to the surrounding width.
3. Fixed: after the 2 s re-read, an empty `new` fails a check naming the app ("the new <app> window is still open 2 s after it showed") and records nothing.
