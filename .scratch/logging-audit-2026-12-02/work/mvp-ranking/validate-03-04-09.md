# Validation of logging-audit Issues 03, 04 and 09

Scope: `.scratch/logging-audit-2026-12-02/issues/03`, `04` and `09`, checked against `Sources/`, `Tests/`, `e2e/src`, `docs/`, `skills/` and `scripts/` at HEAD 4d54cba0. `Sources/` is unchanged since 1af3eea8; every line number below was read at HEAD. Question: if only a minimal first cut is built, which changes give the most after-the-fact debuggability from the day files that `koko log` reads.

What I ran, all read-only:
- `koko log --json`: 5,290 records, 2026-11-28T13:54Z to 2026-12-02T21:34Z. 5,172 are `events` notice and 118 are `socket` notice. There are **0 error and 0 fault records**, 35 `observed` lines and 2,051 `activated` lines.
- `/usr/bin/log show --last 6h --predicate 'subsystem == "dev.diegorv.koko-spaces" AND messageType >= 16'` (error and fault only), grouped by process and category.

Nothing was built, timed or reproduced live. The cost of `invariantViolations()` below comes from reading the code. It was not measured.

## Cross-cutting facts that change the picture

1. **Tests never write the day files.** `EventLog` writes a file only when it is given one (`EventLog.swift:33`). The three defaults that tests use have no file (`Engine.swift:208`, `LiveHUD.swift:26`, `LiveCommandSocketServer.swift:50`). Every `EventLogFile` built in a test uses `temporaryDirectory`: `EventLogTests.swift:9-10, 24, 51`, `LiveCommandSocketTests.swift:202`, and `EventLogFileTests.swift:8`. In the data, 0 of 5,290 day-file records name the fixture-only display `D4E2A7C9`. Test pollution is a unified-log and e2e problem. It is not a day-file problem.
2. **The unified log's error lines are mostly test lines today.** Over the last 6 h:
   - `swiftpm-testing-helper` wrote 1,577 error/fault lines under koko's subsystem. Of these, 991 are `effects` lines (`effect not carried out: restore of window 1 (unknown app): AccessibilityError 1 …`), 297 `variant-recovery`, 133 `runtime-state`, 88 `settings` and 22 `socket` (with `/var/folders/...` paths). 11 are `#4 error` and 11 are `#5 fault` in `events`.
   - `KokoSpaces` wrote **30**.
3. **None of Issue 04's sites reaches the day file.** All of them are bare `Logger`s: `Engine+Termination.swift:9`, `EffectDispatcher.swift:26`, `LiveCommandSocketServer.swift:21`, `EventLogFile.swift:24`, `LiveSettingsFile.swift:16`, `Engine+RuntimeState.swift:10` and `Engine+VariantRecovery.swift:35`. The day file holds no error line at all (fact 0 above).
4. **The events most likely to break state in production are not in the day file.** `EventLogLine.level` (`EventLogLine.swift:55-60`) makes a quiet `observed`, `activated`, `parkLanded`, `pointer` and `launched` event `.debug` unless `shown` changed, so the file never keeps them. This matters for Issue 09.
5. **Evidence that case-index codes really lose information.** The same Mac logged real koko lines in two forms on the same day:
   - before b78e571e: `AccessibilityError 0` (12 lines, 12:00 hour) and `AccessibilityError 1` (4 lines, 16:00 hour);
   - after it: `-25204` (8 lines) and `-25200` (6 lines). The installed `koko.spaces.app` is 0.3.9 at b78e571.

   The fix mattered there because the enum's payload is the code. That is not true of the two enums Issue 04 fixes (see 04).

---

## Issue 03: keep tests out of koko's unified log

### Claims

| Claim | Verdict | Evidence |
|---|---|---|
| The oracle predicate has no process term, and the unit test pins it | CONFIRMED | `e2e/src/oracles/events.ts:119`; `e2e/src/oracles/events.test.ts:103` |
| The defaults `EventLog(.events)` and `EventLog(.socket)` log under the real subsystem | CONFIRMED | `Engine.swift:208`, `LiveHUD.swift:26`, `LiveCommandSocketServer.swift:50`. The subsystem is hard-coded at `EventLog.swift:17`, with no parameter today |
| "About 20 test files build an Engine and none passes `eventLog:`" | PARTIAL | 26 files do (25 plus `Support/RandomEngineRun.swift`). `grep eventLog: Tests` finds 0 |
| "Tests that build … a HUD" | WRONG | No test builds `LiveHUD` (`grep LiveHUD Tests` finds 0). Engine tests pass a fake HUD. The `LiveHUD.swift:26` default change has no effect today |
| The app passes its own logs | CONFIRMED | `KokoSpacesApp.swift:34, 61, 66, 105` |
| Three different `log` forms in the docs, none with a process term | CONFIRMED | `docs/swift.md:81`; `docs/manual-checks.md:37, 63, 363, 430`; `docs/spec/persistence-and-recovery.md:242`; `skills/koko/SKILL.md:124-127`; `scripts/smoke/unplug.py:109` |
| The 19 bare Loggers still log test lines under the real subsystem | CONFIRMED, live | Fact 2 |
| The process is `KokoSpaces` | CONFIRMED | `scripts/bundle.sh:45` |

### Debug value: Low for the day file, Medium for the unified log today, High for e2e

The day file is not touched (fact 1). What 03 fixes is reading the unified log and the e2e oracle. Realistic cases:
1. An agent follows `skills/koko/SKILL.md:124-127`: run `log show` over the whole subsystem and "look for `effect not carried out`". While any worktree runs `swift test`, 991 of the 1,021 such lines in the last 6 h were test lines. The agent then chases `restore of window 1 (unknown app)` as a koko failure.
2. `scripts/smoke/unplug.py:109` counts `effect not carried out` over the subsystem, so it fails or misreports on test lines.
3. zones-01 FAILs c3/c5/c7/c8 on test `#n` lines, which starts a phantom "koko moved windows again" investigation. This is the Issue's own evidence.

These go away once Issue 05 puts effect failures in the day file: readers move to `koko log`, which tests cannot reach.

### Cost

- About 13 files and about 90 lines:
  - `EventLog.swift`: about 6 lines;
  - the 3 defaults;
  - 4 hand-built test logs;
  - the sink (about 30 lines) and its test (about 25);
  - an Engine default test (about 5);
  - the oracle and its test (2 lines);
  - about 12 doc and script lines.
- AC6 needs a live zones-01 run during a `swift test`, which takes owner desk time.
- Risks:
  - the oracle sees nothing if the process name ever differs (it is `KokoSpaces` today);
  - a production call that leaves out `eventLog:` disappears from the oracle (none does today).
- No privacy, disk or hot-path cost.

### Dependencies

- Blocked by none.
- As a blocker of 07, 08, 09 and 10 it is **soft**. New lines are prefix-free and parse as `other` (`events.ts:38-41, 72`), and the oracle reads no level. The false FAILs come from today's `#n` lines whatever is added.
- It becomes hard only if a later Issue makes the oracle *fail* on a new line, for example on `invariant broken`.

### Minimal slice

- `AND process == "KokoSpaces"` in the oracle predicate and in its pin. That is 2 lines and gives all of the e2e value.
- The same term in `SKILL.md:124` and `unplug.py:109`, the two consumers that count failures.

It leaves out:
- the test subsystem: it changes labels, not volume, so it does not help the store's retention, and the process term already covers every reader;
- the recording sink: no criterion of 03 uses it, so build it with the first Issue that does;
- the other docs: Issue 20 rewrites them around `koko log`;
- the live run: the pinned predicate plus one manual live check is enough.

### Wrong, overbuilt or missing

- WRONG: "a HUD" (see the table above).
- Overbuilt: the recording sink as a deliverable of this Issue.
- Redundant with the process term: the test subsystem. Its acceptance check is also limited to `events`, while the noisy test lines that readers trip on are in `effects` (fact 2).
- Missing: the process term does not tell two koko builds apart (`work/persistence.md` L12 notes 20+ other `KokoSpaces` sessions). For e2e, `processImagePath` of the build under test would be exact.

---

## Issue 04: privacy fixes and one failure helper

### Claims

| Claim | Verdict | Evidence |
|---|---|---|
| Quit line puts the combination and profile in public | CONFIRMED | `Engine+Termination.swift:33-34` (bare `termination` Logger, :9) |
| Pointer point public | CONFIRMED | `EffectDispatcher.swift:233`, `.debug`, bare Logger, so not even kept in the store by default |
| Socket path public | CONFIRMED | `LiveCommandSocketServer.swift:65, 147`. The path is under Application Support (`CommandSocketPath.swift:15, 21, 28`). Live test lines show `/var/folders/...` paths |
| `\(error)` public | CONFIRMED | `LiveCommandSocketServer.swift:71, 320` |
| Event-log append error public | CONFIRMED | `EventLogFile.swift:108`; the error carries `NSFilePathErrorKey` (:104). Report 4.2 cites :109; the Issue's :108 is right |
| Settings decode text public | CONFIRMED | `LiveSettingsFile.swift:63-65, 68-69` |
| Bundle id public in `effect not carried out`, description already private | CONFIRMED | `EffectDispatcher.swift:284-289, 333-343` |
| `announce on <screen>` public | CONFIRMED | `LiveHUD.swift:52-53` |
| `localizedDescription` public in LaunchAtLogin and TCC | CONFIRMED | `LaunchAtLogin.swift:54-55`; `TCCAccessibilityEntryResetter.swift:21`. Live test line: `register failed: The operation couldn't be completed. (…Refused error 1.)` |
| Four hand-written error formatters | CONFIRMED | `LiveSettingsFile.swift:169-176`; `Engine+RuntimeState.swift:137-143` (the Issue says 138-144); `EffectDispatcher.swift:284-289`; `Engine+VariantRecovery.swift:37-40` (code only). Live: `Could not archive … (error 512)` has no type |
| Callers of `reportMirrorProblem` | CONFIRMED | `Engine+Settings.swift:308-310` (the Issue says 309-311), which already unwraps `SettingsWritePreparationFailure.cause`; `Engine+VariantRecovery.swift:70, 109` |
| `SettingsError` and `RuntimeStateError` codes are case indexes | CONFIRMED but low impact | Each has **2 cases** (`SettingsError.swift:2-7`, `RuntimeStateError.swift:2-8`). Codes 0 and 1 already tell them apart and change only on a reorder. The useful datum, the schema version, is in the payload and in no code |
| `AccessibilityError` is out of scope | CONFIRMED | `AccessibilityError.swift:17-24` |
| The Issue's table is complete for public error and path text | CONFIRMED | A grep of `privacy: .public` with error, path or localizedDescription finds only these sites |

### Debug value: Low on its own

- **Privacy half: no gain for debugging, and some loss.** No site reaches the day file today (fact 3). Each change moves text that helps diagnosis out of the public part:
  - the decode error's coding path;
  - which combination and profile the quit saved;
  - the pointer point.
  Until Issue 21 adds the `private` field, or Issues 12 and 14 add indexes and keys-only text, the day file would have less to show once Issue 05 routes these lines.
- **Helper half: Medium, but only after Issue 05.** Cases:
  1. "My variants or settings reverted." Today the line is `Settings write failed… (error 513)`, unified only and with no type. With 04 and 05 it becomes `… CocoaError NSCocoaErrorDomain 513 errno 13` in the file, so a permission failure can be told from a full disk (`ENOSPC`) or a sandbox refusal.
  2. A state.json write fails. The errno names the cause.
  3. The settings decode line gets **worse** under 04 alone. Its public part becomes `DecodingError <domain> <code>` (from memory: `NSCocoaErrorDomain` 4864/4865), and the key path becomes private, until P1-36 (Issue 14) adds a keys-only text.
- The most frequent real error line, `effect not carried out` (30 today), gains nothing. It already shows type and the AX code, and its domain repeats its type.

### Cost

- About 12 source files and 1 new one: roughly 90-100 production lines.
- 3 new test files: roughly 140 lines.
- `SettingsWritePreparationFailure` becomes `package`.
- No e2e or oracle risk: no `events` line changes, and the `effect not carried out` and `announce on` texts are kept.
- No disk or hot-path cost. Privacy improves.

### Dependencies

- Blocked by none.
- As a blocker of Issue 05 it is **partial**. The most valuable line 05 routes, `effect not carried out` (`EffectDispatcher.swift:287-289`), is already SW-28-clean under D5(b). The runtime-state `log` and `reportMirrorProblem` keep the error private or log only a fixed sentence and a code. These can go to the day file without 04.
- 04 is needed only before routing the termination, socket lifecycle, settings decode, login-item, TCC and event-log append lines.
- The owner's D1 already puts private parts in the 0600 day file. The remaining concern is what the default `koko log` output shows when it is pasted somewhere.

### Minimal slice

- The helper: a public part `<Type> <domain> <code> [errno <e>]` and a private part, the description. It is used at the four hand-written sites. That is about 35 production lines and about 6 tests.
- For koko's own error enums, print `String(describing:)` publicly (for example `unsupportedSchemaVersion(7)`). It survives a reorder, carries the version, and makes the `CustomNSError` codes and their per-case tests unnecessary.

It leaves out the privacy edits. They are one-token changes and can ride along, but only together with the replacement public text (indexes, keys only). Otherwise they wait for Issues 12 and 14.

### Wrong, overbuilt or missing

- Overbuilt: stable codes and one test per case for two 2-case enums.
- Counterproductive:
  - Making the pointer point private (:233). It is a screen coordinate, not personal data, and Issue 06's debug tier would lose it for pointer bugs across displays, which nobody has tested by hand.
  - Making the whole decode text private without P1-36's keys-only text in the same change.
- Inconsistent: D11 makes slot names (the user's labels for displays) private, but the macOS display name in `announce on` stays public.
- Missing:
  - `HotkeyError.registrationFailed(status:)` (`HotkeyError.swift`) loses its OSStatus through the helper in the same way. Relevant when Issue 18 logs it.
  - The helper's domain repeats the type for Swift types (`CocoaError`/`NSCocoaErrorDomain`). It adds information only for a bare `NSError`.

---

## Issue 09: invariant check in production

### Claims

| Claim | Verdict | Evidence |
|---|---|---|
| `invariantViolations()` checks 13 rules, and only tests call it | CONFIRMED | `WorkspaceState+Invariants.swift:5`; `Invariant` has 13 cases; callers are in 10 test files, none in `Sources/` |
| Guards swallow orphans and missing members | CONFIRMED | `WorkspaceState+Membership.swift:45, 92, 104`; `WorkspaceState+Observed.swift:450, 473-474, 555, 711-713`; `ReadModel.swift:395` (`compactMap` drops a member with no window); `SettingsWindowModel.swift:709, 783` (`uniquingKeysWith first`) |
| P2-58: two windows that share a binding keep the first | PARTIAL | `Observed.swift:170-172, 781` are window-binding dictionaries. `:163` keys the observation's answers by pid; it is not a window binding |
| P2-79: a place with no end is kept forever | CONFIRMED | `WorkspaceState+WaitingPlaces.swift:168`. The clock is rebuilt at launch (:217-218), so this can only happen within one run |
| P2-94: `uniqueKeysWithValues` traps on every state write | CONFIRMED | `VariantMirror.swift:15`, built in `startWrite` (`Engine+RuntimeState.swift:84`) and at `Engine+VariantRecovery.swift:52, 99, 130` and `Engine+Settings.swift:286` |
| Rules 11, 12 and 13 put variant names in the detail | CONFIRMED, incomplete | :145, 149, 159, 191. **Missing**: :166 puts a bundle id (`app.rawValue`) in rule 12's detail |
| Hook site: `persist(after:from:)` | CONFIRMED | `Engine+RuntimeState.swift:39`, called after every event (`Engine.swift:483, 486`) |
| A separate check "after the `launched` event" | Redundant | `launched` goes through `process`, and empty to launched is `.other` |
| `Engine.state` is `private(set)` | CONFIRMED | `Engine.swift:28` |

### What the check costs, from reading the code

The function makes one pass and builds its detail strings only for a violation. With W windows, M members, D displays, S workspaces, V variants, A configurations per variant and P placements per arrangement:
- rules 1-5 and 7-10: O(W + M + D·S), using hashed sets and dictionaries (`memberships`, `shownOn`);
- rule 6: O(parked W·D + active P·D) rectangle containment tests;
- rule 11: O(S·V·A·P) lookups, plus a trim and a lowercase per variant;
- rules 12 and 13: per (variant, configuration), one `label` String is built (:159), the seats are sorted (:162) and the remembered keys are sorted (:187), **even with no violation**. These are the only allocations on the clean path.

On the Issue's fixture (3 displays, 9 workspaces with 3 variants each, 200 windows, about 3 configurations), that is about 81 arrangements, about 2-3k hashed lookups, about 600 rectangle tests and about 160 small allocations and sorts. My estimate, not measured: tens of µs in release and a few hundred µs in a debug build.

For comparison, the Engine already pays a whole-state copy and `==` on **every** event, pointer included (`RuntimeStateChange.swift:19-24`). On `.other` it also builds `VariantMirror(state)` and encodes state.json. `RandomSequenceTests.swift:966-969` already runs the check after each of 1,000 random steps per seed. The cost is not a concern.

The Issue's 1 ms timing test would run under `swift test`, a debug build with parallel suites. That build is the wrong one to measure, the test can flake, and it could push the Issue onto its narrower trigger for no reason.

### Debug value: Medium

What becomes diagnosable:
1. **A window disappears from every workspace** after an observation. Today the guards hide it, and the quiet `observed` line is `.debug`, so it is absent from the file (35 `observed` lines in 5 days). With 09 the file shows `invariant broken everyWindowInExactlyOneWorkspace … is in 0 workspaces`. That is useful only if the line names its event (see Missing).
2. **After a display is unplugged or replugged**, one workspace is shown on two displays, or `desk.shown` lacks a display (rules 1 and 9). A display change is notice-level, so the fault line pins the display-change path, which has not been hand-tested on multiple displays.
3. **A duplicate workspace number** from an older or hand-edited state.json. Today koko crashes on every state write and leaves no line in the file. With the fix and the check, koko does not crash and the fault line follows `#n launched`.

Limits:
- It checks that the state agrees with itself, not that the state matches the desk. The common field bugs, such as parks and restores not carried out and AX timeouts (30 real failures today), are invisible to it.
- Random tests already hold every invariant after every step, so production breaks need inputs the generator lacks.
- How often it fires is unknown, and should be never.

When it does fire, it turns "something is off" into "event #n broke rule X".

### Cost

- Full Issue: roughly 350-450 lines in 8-10 files:
  - split `InvariantViolation` into ids and names (about 25 `report` calls);
  - separate Engine checks for P2-58 and P2-79;
  - 13 per-rule Engine tests (`InvariantTests` already covers each rule);
  - the timing fixture and test.
- Risks:
  - a violation whose detail changes on every event (rule 1's lists) writes one line per change;
  - the debug-build timing test can flake.
- No e2e risk: the line parses as `other`.
- Disk: negligible. Privacy: the variant names and bundle ids above.

### Dependencies

- Blocked by 03: **soft.**
  - The line does not match the oracle's shapes, and the oracle reads no level.
  - The tests can read lines with the pattern in `EventLogTests.swift:16-20`, or test a pure dedupe step.
  - It becomes hard only if a follow-up makes e2e FAIL on `invariant broken`, which is a good idea because every live run would then check the invariants. Test-runner faults would then need the process term.
- Unstated soft dependency on 01: without `seq`, the order in the file is the only link between the fault line and its event, so the line must carry the event itself.

### Minimal slice

About 30-40 production lines and 60-80 test lines in 4-5 files:
- In `Engine.process`, after `handle`, for every event but `pointer` (or only when the change is `.other`, which needs `persist` to return its change): run the check.
  - Keep a `Set<String>` of the open violations, keyed by `(invariant, detail)`.
  - Write each new one at `.fault` through `eventLog`: `invariant broken <invariant> at #<n> <kind>: <detail>`.
  - Run it **before** `persist`, so the line reaches logd before anything in the write path can trap.
- In the 4 detail strings, write the variant index instead of the variant name. That makes the whole detail public ids and needs no split of `InvariantViolation`. Tests assert on `.invariant` only (`InvariantTests.swift:48-56`), so they keep passing.
- `VariantMirror.init`: `uniquingKeysWith: { _, last in last }`, plus one test.
- Tests:
  - the pure dedupe: written once, written again after it clears and returns;
  - one Engine test through `launched` with a broken persisted state;
  - the mirror test.

It leaves out P2-58, P2-79, the ids/names split, the 13 per-rule Engine tests, the permanent timing test (record one release-build number in the PR instead) and the narrower trigger.

### Wrong, overbuilt or missing

- **Missing: the line must name the event that broke the state** (`#n` and its kind, inside the text, not as a prefix). The events most likely to break state in production log `.debug` and are not in the file (fact 4). Without the event, the fault line sits under an unrelated notice line.
- **Underspecified, P2-94:** `variantDefinitions` keeps the *last* workspace with a number (`WorkspaceState+VariantDefinitions.swift:13-15`), but the codebase's usual `{ first, _ in first }` keeps the first. Using it would pair workspace A as owner with workspace B's definitions, and reconcile could then move variant definitions between workspaces. That turns a crash into silent damage to settings.json.
- Missing: the bundle id at :166.
- Redundant: the separate hook after `launched`.
- Overbuilt: the 1 ms debug-build timing test, splitting `InvariantViolation`, the 13 Engine-level per-rule tests, and P2-58 and P2-79 as separate checks. Both have "never" volume, and P2-79 can only happen within one run.
- Citation: P2-58's `Observed.swift:163` is not a binding dictionary.
- The `E2E: quick, day-02` line proves nothing about the feature, because no scenario breaks an invariant. It only shows that the oracle still parses.

---

## Ranking for a minimal first cut (debug value per unit of work)

1. **09, minimal slice.** About 100 lines in all, and the only one of the three that adds a new kind of evidence to the day file today. It needs the event in the line and the mirror tiebreak.
2. **04, the helper only.** About 35 lines plus tests. It pays off only together with an Issue 05 slice that routes failure lines into the file. Skip or defer the privacy edits, because they remove debug text until Issues 12, 14 and 21 land.
3. **03, the 2-line oracle predicate plus `SKILL.md` and `unplug.py`.** This is about e2e and unified-log hygiene and gives nothing for the day file. Cheap enough to do anyway. Its blocking of 07-10 is soft.
