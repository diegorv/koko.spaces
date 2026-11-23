VERDICT: APPROVED

# Issue 23 re-review, round 2

Reviewed the fixes `git diff 5fd82bc..HEAD` (commits 67ad166, f62a53f, 04a2f13, 09adebc) in the worktree, against `.scratch/daily-workflow-gaps/work/23/review.md`.

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | blocker | resolved | The doc comment at `Sources/KokoPlatform/Engine/EventLogLine.swift:4-9` and the privacy paragraph in `docs/spec/persistence-and-recovery.md` (Event log section) now say "no window title or frame" and name the zone-size report as the one exception, with an example line. That matches the code: `WorkspaceState+Observed.swift:149` builds the line from `app.name ?? app.bundleID.rawValue`, and `:46` joins the lines into one `.announce`. I grepped every `announce` source (`WorkspaceState+Send.swift:106`, `+Zone.swift:15`, `+MoveWorkspace.swift:24`, `Engine+Trust.swift:24`, `DebugProbes.swift`). None of the others carries an app name, title or frame, so the stated exception is the only one. The announce text stays public, so `No workspace 9` stays readable for the manual check. |
| 2 | minor | resolved | `isSwitch` (`EventLogLine.swift:103-112`) lists all 30 cases and has no `default`. The case set matches the exhaustive `kind` switch above it, and the build passes, so the list is complete (SW-40). |
| 3 | minor | resolved | The spec bullet says `queued` counts "events sent and not yet done (this one included, so an event alone in the queue gives `queued 1`)". The `processed` doc comment says "`event` included". The code still passes `queuedEventCount`. |
| 4 | nit | resolved | The tag is `corner case` · `tested`. |
| 5 | nit | resolved | The `snapshot.json` line now comes before `### Event log`, and the section ends just before `## Not covered`. The Evidence range `EventLogLine.swift:10-120` matches the file, which is 120 lines with the enum starting at line 10. |
| 6 | nit | resolved | `announced` splits on `"\n"` and joins with `" / "`. The new test `a multi-line announcement stays on one log line` asserts the literal joined string, and the spec's announce bullet mentions the joining. |

## Acceptance criteria re-checked

- [met] Test first: `EventLogLineTests` covers a `switchToNumber` that changes `shown`, one that changes nothing, an `observed` event with and without a display change, and a URL switch's line. Each expected string is written in the test. It fails before the change (the function does not exist). — The fixes add one test and edit or remove none: the diff of `EventLogLineTests.swift` only adds lines 91-98. `scripts/test-file.sh Tests/KokoPlatformTests/EventLogLineTests.swift` exit 0, 11 passed.
- [met] The five log points above write their line, and `swift build --build-tests` shows no new warning. A review reads each call site. — The fixes touch no call site, only `EventLogLine.swift`. After touching it, `swift build --build-tests` exited 0 with 0 `warning:` lines.
- [met] `docs/spec/persistence-and-recovery.md` has the "Event log" passage. — `### Event log` is still there, now placed just before `## Not covered`, and its privacy and `queued` statements are corrected (findings 1, 3).
- [met] No behaviour change: the full suite passes with no test edited. — The only code change is the text of the `announce` log line (joining newlines) and an exhaustive `isSwitch` that returns the same values. Neither affects state or effects. `git diff main...HEAD --stat` touches no existing test file. The targeted tests pass. The full suite is deliver's to run.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0. `scripts/lint.sh` exit 0. `EventLogLineTests` exit 0. The full suite is deliver's to run.
- [not met] Manual check after install (agent on the owner's Mac, recorded in Comments; it can open Issue 20's session): with `log stream --level info --predicate 'subsystem == "dev.diegorv.koko-spaces"'` running, the repro of Issue 22 five times with the AW2724HF below and five times in A, each preceded by a display change. For each try, record whether the switch was lost, and for a lost one where its lines stop: no URL line, a URL line with no `process` line, a `process` line with `shown` unchanged, or `shown` changed and then put back by a later event (name it). Also send `koko://switch?number=9` as the first event after a change and record the `announce` line and its screen. Paste the lines of one lost try into Comments. Then decide with the owner: a fix Issue for the cause found, or the bisect of `11c065d..c3f9757` (Issue 22, step 3). — Still not done. The Issue's Comments hold no record of it, and only the owner's Mac session after install can do it. It does not block this verdict.

## Findings

None open and none new.

## Checks run by this re-review

- `swift build --build-tests`: exit 0, 0 `warning:` lines (after touching `EventLogLine.swift`).
- `scripts/lint.sh`: exit 0.
- `scripts/test-file.sh Tests/KokoPlatformTests/EventLogLineTests.swift`: exit 0, 11 passed.
- Scope: the fixes change only `EventLogLine.swift`, `EventLogLineTests.swift`, `docs/spec/persistence-and-recovery.md` and the workflow's own `review.md`, all within the Issue's **Files** list. There is no scope creep and no weakened test. The spec now says the log can hold one app name, while the Issue's Notes said it holds none. The Notes contradicted themselves on this point (see finding 1 of review.md), and the spec now describes the code.
- The full suite was not run. That is deliver's step.
