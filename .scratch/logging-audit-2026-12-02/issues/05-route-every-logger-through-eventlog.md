# 05: Every log call goes through EventLog, so effect failures and the lifecycle, trust, settings and socket lines reach the day file

**Status:** wontfix
**Blocked by:** 01, 04

**What to build:** The 19 bare `Logger`s become `EventLog` calls that keep their category and their unified-log text, so those lines reach the day file with the level they have today. The `effect not carried out` line gains its duration, and a cancelled effect says so. The two lines that repeat on every observation, the re-park cap and "shown in the state but seen at its park point", are logged once per window until their cause changes. A test run no longer logs under koko's subsystem in any category.

Source: logging audit 2026-12-02 ([report](../report.md), section 8, Issue 05)
Decisions: D8 (a process-wide sink set once at start for the app layer and the Live* services, injection kept for the Engine and the dispatcher): recommended, open at triage. D1: decided by the owner, the private part reaches the day file in a separate `private` field printed only with `koko log --private`, after this Issue. D2: decided by the owner, `.info` and `.debug` go to a `debug-*.jsonl` tier, which is Issue 06.

## Problem and evidence

Today 19 `Logger(subsystem:category:)` declarations in 18 files write only to the unified log, which kept koko's notice lines for about 10 h at the time of the audit. 44 `effects` errors, 41 `trust` lines and 24 `termination` lines in those 10 h are in no file. Section 8 counts about 45 calls in P1-04. Their category, sites and level today:

| Category | Sites | Level now |
|---|---|---|
| `app` | `KokoSpacesApp.swift:95, 111, 122` | notice |
| `url` | `AppDelegate.swift:34, 38` | notice |
| `settings` | `LiveSettingsFile.swift:63, 68, 82` and its `log` helper at :170 (called from :143, 149, 165) | error |
| `launch` | `SingleInstance.swift:15` | notice |
| `hotkeys` | `CarbonHotkeyRegistry.swift:57, 90` | error |
| `setup` | `TCCAccessibilityEntryResetter.swift:19, 21` | notice, error |
| `mouse-tap` | `LiveMouseTap.swift:58` | error |
| `boot-session` | `BootSessionReader.swift:18, 23` | error |
| `pointer` | `PointerService.swift:99` | error |
| `login-item` | `LaunchAtLogin.swift:54` | error |
| `runtime-state`, `bar-snapshot` | `Engine+RuntimeState.swift:138-144` (helper, called from :21, 25, 95 and :123) | error |
| `variant-recovery` | `Engine+VariantRecovery.swift:39, 63` | error, notice |
| `observing` | `Engine.swift:218` | notice |
| `termination` | `Engine+Termination.swift:19, 33` | notice |
| `effects` | `EffectDispatcher.swift:78, 233, 287` | notice, debug, error |
| `trust` | `Engine+Trust.swift:20, 28` | notice |
| `socket` | `LiveCommandSocketServer.swift:65, 71, 105, 126, 131, 147, 155, 201, 206, 215, 317, 320`. The server already holds an `EventLog(.socket)` for its request lines (`requestLog`), yet the lifecycle lines skip the file | error, notice |
| `event-log` | `EventLogFile.swift:24, 108` | error. It reports the day file's own failure, so it cannot be routed into that file. It is the one declaration that stays; Issue 02 makes the failure visible in the file as a gap line |

Rows of the report in scope:

| ID | Where | Silent today | Proposed line | Reaches the file | Volume |
|---|---|---|---|---|---|
| P1-04 | the table above | None of it reaches the day file | Each call through `EventLog`, keeping the text | yes, after this Issue | 50-200 a day |
| P1-63 | `EffectDispatcher.swift:274-289` | `effect not carried out` is bare. It has no duration, and a `CancellationError` reads as an AX failure (the AX code is right since b78e571e). 44 in 10 h | The same text through `EventLog`, category `effects`, `.error`, with `after <ms> ms`, and `cancelled` when the effect was cancelled | yes | about 44 in 10 h |
| P1-67 | `EffectDispatcher.swift:76-80, 139-144` | Past the re-park cap, a bare notice repeats on every observation: `window <k> escaped again past the re-park cap; left alone` | `re-park capped window <k> (<n> in <s> s), left alone`, once per window per period | yes | rare |
| P1-70 | `Engine.swift:216-220, 509` | `window <k> is shown in the state but seen at its park point` repeats on every observation, as a bare notice | The same text, once per window until the window is seen anywhere else | yes | rare |
| P2-13 | `Engine+VariantRecovery.swift:62-64` | The archive notice `Variant recovery copies: <path>.<detail>` never reaches the file | The notice through `EventLog`, with the path private. The workspace numbers in `<detail>` stay public as today | yes | rare |

The unified-log text of these lines is read by existing tools: `scripts/smoke/unplug.py:111` and `docs/manual-checks.md:63, 78` count `effect not carried out`, and `skills/koko/SKILL.md:121` tells agents to look for it. The prefix `effect not carried out: ` therefore stays.

`.scratch/slow-app-moves/issues/01-a-park-or-restore-the-app-does-not-answer.md` could only match the four Unity failures to koko's events by timing: the failure line is in the unified log alone and has no link to its event. This Issue moves the line into the file. In the file, `seq` and the millisecond time from Issue 01 order the failure among the events around it. An explicit event index on the failure line is not part of this Issue. That Issue stays open.

Two rules of this Issue come from other Issues. Issue 04 comes first so that nothing sensitive is routed: after it, no path, slot name, profile name or error text is in a public part. Until the `private` field of D1 exists, the file holds the public part only, so `url` lines, the variant recovery path and every other private part stay out of the file. `.debug` and `.info` lines (`EffectDispatcher.swift:233`) reach the unified log only until Issue 06.

## Acceptance criteria

- [ ] No `Logger(subsystem:` remains in `Sources` outside `EventLog.swift`, except the `event-log` one in `EventLogFile.swift`. A check in `scripts/lint.sh` fails the build on a new one.
- [ ] Each routed line keeps its category and its unified-log text, and reaches the day file at the level it has today (notice, error or fault). `EventLogRecord.Category` knows the 19 names (Issue 01 made it open to unknown values), and `koko log --category <name>` accepts each of them.
- [ ] D8 recommended: the composition root sets the process-wide sink once, at start. A line logged before it is set, or in a process that never sets it, goes to the unified log only.
- [ ] A test process logs under the test subsystem from Issue 03 in every category. After `swift test`, `log show --last 10m --predicate 'subsystem == "dev.diegorv.koko-spaces"'` shows no `swiftpm-testing-helper` line. This completes the check Issue 03 can state only for category `events`.
- [ ] The effect failure line reads `effect not carried out: <summary>: <Type> <domain> <code> after <ms> ms` in category `effects` at `.error`, with the type, domain and code from the helper of Issue 04. When the error is a cancellation it reads `effect not carried out: <summary>: cancelled after <ms> ms`. The bundle id follows D5 (recommended, open at triage). The word order is open; the prefix is not.
- [ ] A window past the re-park cap logs one `re-park capped` line per period, however many observations follow. A window shown in the state but seen at its park point logs one line, and logs again only after it has been seen elsewhere and comes back.
- [ ] The archive notice reaches the file without the path. (Section 8 reads the row as "an events copy". This Issue keeps the category `variant-recovery`; triage can ask for a copy in `events`.)
- [ ] Tests, written first and seen failing:
  - [ ] the dispatcher with a failing fake window system writes one `.error` record to the recording sink of Issue 03, with the prefix, the summary and `after <n> ms`;
  - [ ] the same with a cancelled effect: `cancelled`, and no AX-looking code;
  - [ ] a window that stays past the re-park cap for several observations gives one record; so does a window left at its park point;
  - [ ] one routed line from each of the other categories reaches the file with its category;
  - [ ] `koko log --category effects` over such a file.

E2E: quick

## Comments

- 2026-12-02: Filed from the logging audit at 62443f28. Line numbers are at that commit. Not reproduced live.
- 2026-12-02: Issue 21 adds the `private` field and `koko log --private`. Until it lands, a routed line reaches the file with its public part only, as every line does today. SW-28's text "Log with `Logger(subsystem:category:)`" changes with this Issue; the amendment is in Issue 20. Nothing here depends on a display, and nothing was checked on several.
- 2026-12-02: `slow-app-moves` Issue 01 is now `ready-for-agent`: a park or restore that times out is retried for up to 30 s, each failed attempt writes a debug line, and only then the `effect not carried out:` line is written, unchanged. It edits the same dispatcher failure path as this Issue. Whichever lands second keeps the other's retry lines and builds on its failure line.
- 2026-12-02: Moved to Issue 22, the MVP cut ([ranking](../work/mvp-ranking/ranking.md)), and routed there by injection without the D8 sink:
  - the Engine and composition-root sites;
  - P1-63 as it is today;
  - P1-67, P1-70 and P2-13.

  Still here:
  - the `boot-session`, `login-item`, `setup` and `launch` sites;
  - the lint fence;
  - the test subsystem;
  - P1-63's `after <ms> ms`.

  P1-63's `cancelled` rests on a wrong premise: a cancellation already prints `CancellationError` (`EffectDispatcher.swift:285`). The blocks on 01 and 04 are soft, because the file exists before any service starts (`KokoSpacesApp.swift:33-34`).
- 2026-12-03: Closed as `wontfix` on the owner's choice, after the review of the remaining Issues against the code at b5214e59 ([review](../work/review-2026-12-03/review.md)). Issue 22 routed every Engine, app and service logger to the day file. Four bare `Logger`s are left, on rare paths: the Accessibility reset (`TCCAccessibilityEntryResetter`), `LaunchAtLogin`, `BootSessionReader` (its failure shows as `boot 0` in the launch record) and `SingleInstance` (a second copy exits before it could write). `EventLogFile`'s own logger has to stay. Dropped: the D8 sink (it conflicts with SW-16), `cancelled` (a cancellation already prints `CancellationError`), the test subsystem (the oracle and the skill filter on the process since Issue 03), and P1-63's `after <ms> ms`, which belongs to `slow-app-moves` Issue 01. Not taken, on the owner's word if a new service ever logs outside the day file: a fence in `scripts/lint.sh` that fails on `Logger(subsystem:` outside an allow-list.
