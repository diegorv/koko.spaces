# 22: The day file keeps koko's error and lifecycle lines, the private part of every line, and which build ran

**Status:** ready-for-agent
**Blocked by:** none

**What to build:** Three parts:

1. **Route the Engine and composition-root loggers into the file.** The bare `Logger`s in the table below become `EventLog` calls. Each keeps its category, its level and its unified-log text, so its lines reach the day file. Each class gets its `EventLog` by injection, from the root or from the Engine's own `eventLog`; there is no process-wide sink.
2. **Keep the private part.** All of Issue 21: a `private` field on the record, printed only by `koko log --private`.
3. **Name the build.** The root writes one launch record per run before anything else.

The doc lines these changes make wrong change in the same PR.

Source: MVP cut of the logging audit, Change 2 ([ranking](../work/mvp-ranking/ranking.md), section 3), built from:
- Issue 05: the Engine and root sites, P1-04, P1-63 as it is today, P1-67, P1-70 and P2-13;
- Issue 21, whole;
- Issue 01: P1-05, the launch record alone;
- Issue 20: the doc lines listed below.

Decisions:
- **D1, decided by the owner:** the private part goes to its own field.
- **D8, not taken:** injection reaches every routed class. The day file exists before settings load and before any service or the Engine starts (`Sources/KokoSpaces/KokoSpacesApp.swift:33-34`), and a process-wide sink would conflict with SW-16 ([validate-05-06-20](../work/mvp-ranking/validate-05-06-20.md)).
- **D5:** the failure line keeps the bundle id public, as the code does today (`EffectDispatcher.swift:276-284`).
- **D2 is not needed:** every routed line is notice or error.

## Problem and evidence

- **No errors in the file.** The day files hold no error or fault record: 5,287 records in 5 days, all notice. In about 8 h, the unified log held 56 `effects` errors, 40 `trust` lines and 24 `termination` lines, and it keeps them only for about 8-10 h ([validate-05-06-20](../work/mvp-ranking/validate-05-06-20.md), [ranking](../work/mvp-ranking/ranking.md) C24).
- **Bare loggers.** 19 bare `Logger(subsystem:` declarations exist outside `EventLog.swift` (`grep` in `Sources`, checked at 4d54cba0).
- **The private part is dropped.** `EventLog.log` writes the record with `text: publicPart` only (`Sources/KokoPlatform/EventLogFile/EventLog.swift:33-34`), and `EventLogRecord` has no field for the private part (`Sources/KokoCore/EventLog/EventLogRecord.swift:23-27`). The HUD text is the private part of `announce on` (`LiveHUD.swift:52-53`): 706 announce lines in the files have no text ([validate-01-02-21](../work/mvp-ranking/validate-01-02-21.md)). The same holds for the CLI's typed selectors and refusal messages.
- **No build identity.** No record names the build that ran. `AppVersion` has `shortVersion`, `build` and `gitCommit` (`Sources/KokoCore/SettingsWindow/AppVersion.swift`).
- **Unknown categories are skipped.** `EventLogRecord.Category` is closed to `events` and `socket` (`EventLogRecord.swift:10-13`), and `records(in:)` skips a line that does not decode (`:47-50`).

Of the 15 real bugs replayed ([bug-replay](../work/mvp-ranking/bug-replay.md)), this Issue answers:
- B1 Q1: which park or restore of Unity failed, and with what error;
- B3 Q2: whether the moves at relaunch failed;
- B4 Q1: the fill text the HUD showed.

It also maps a pid to an app through the private part, for the lines of Issues 23 and 24.

Sites routed (category, then sites, the level they keep, and what goes in the private part):

| Category | Sites | Level | Private part |
|---|---|---|---|
| `effects` | `EffectDispatcher.swift:287` (`effect not carried out`, P1-63 as today: no `after <ms>`, no `cancelled`); `:78` (re-park cap, P1-67, once per window) | error; notice | the error description, as today |
| `trust` | `Engine+Trust.swift:20, 28` | notice | none |
| `termination` | `Engine+Termination.swift:19` (quit timeout), `:33` (arrangement saved at quit) | notice | at `:33`, the combination and the profile name |
| `runtime-state`, `bar-snapshot` | `Engine+RuntimeState.swift:138-144` (the helper; called from `:21, 25, 95, 123`) | error | as today: the error |
| `variant-recovery` | `Engine+VariantRecovery.swift:39`, `:63` (P2-13) | error, notice | at `:63`, the path |
| `observing` | `Engine.swift:218` (P1-70, once per window until it is seen anywhere else) | notice | none |
| `socket` | the lifecycle lines of `LiveCommandSocketServer.swift` (`:65, 71, 105, 126, 131, 147, 155, 201, 206, 215, 317, 320`), through the file its `requestLog` already writes to | error, notice | the socket path and the error text |
| `app` | `KokoSpacesApp.swift:95, 111, 122` | notice | none |
| `url` | `AppDelegate.swift:34, 38` | notice | the URL |
| `settings` | `LiveSettingsFile.swift:63, 68, 82` and its helper at `:170` | error | paths and error text |
| `hotkeys` | `CarbonHotkeyRegistry.swift:57, 90` | error | none expected; check at build |
| `mouse-tap` | `LiveMouseTap.swift:58` | error | none expected; check at build |
| `pointer` | `PointerService.swift:99` | error | none expected; check at build |

Rule for every routed line:
- **Private part:** a path, a URL, an error's description, and a workspace, profile or slot name.
- **Public part:** ids, counts, codes, type names, and the bundle id in the failure line.
- **No line may get worse:** it never loses public text it has today unless the same text moves to the private part.

The launch record:
- **Text:** `launch pid <p> version <v> build <b> commit <c> bundled <y/n> macOS <v> boot <id>`.
- **Where:** category `app`, at notice, written right after the root builds `eventLog` (`KokoSpacesApp.swift:34`), before the settings load.
- **Missing values:** `unknown` when a value is missing, and `bundled n` under `swift run`, where `AppVersion` is all nil.
- **Boot id:** the raw value of the `BootSessionID` that `BootSessionReader.current()` returns (`Sources/KokoPlatform/BootSession/BootSessionReader.swift:14`), so two runs in one boot share it.

## Acceptance criteria

- [ ] **Routing:**
  - Every site in the table writes through an `EventLog` and keeps its category, its level and its unified-log text.
  - Its record reaches the day file.
  - `EventLogRecord.Category` has a case for each category in the table, and `koko log --category <name>` accepts each of them.
- [ ] **Injection only:** no global or static `EventLog` and no process-wide sink. Each routed class gets its `EventLog` from the composition root or from the Engine's `eventLog`.
- [ ] **Once per window:** the re-park cap notice and the park-point notice are each written once per window until their cause changes, however many observations follow.
- [ ] **Privacy:** no routed line has a path, URL, error description, or workspace, profile or slot name in its public part. The failure line keeps its prefix `effect not carried out: ` and its public summary, bundle id included.
- [ ] **The private field** (Issue 21's criteria):
  - `EventLogRecord` gains an optional `private` field. A record with no private part encodes without the key, and a record written before this Issue still decodes.
  - `text` stays the public part alone, so the public text of every existing line is byte-identical.
  - Without `--private`, `koko log` prints exactly what it prints today, plain and `--json`, and `--json` leaves the `private` key out.
  - `koko log --private` prints `<time> <category> <level> <text> | <private>`, and `--private --json` keeps the `private` key.
  - `--private` combines with `--last` and `--category`, and is a usage error on any other command.
  - The day files stay mode 0600.
- [ ] **The launch record** is the first record of every run and has the fields above.
- [ ] **Docs** describe what the file now holds:
  - SW-28 (`docs/swift.md:80`) says lines go through `EventLog`, and that the private part also goes to koko's own 0600 day files, printed only by `koko log --private`;
  - `docs/spec/persistence-and-recovery.md` "Event log" (`:252`, "events and socket", "public parts only");
  - `docs/spec/cli.md` "koko log" (`:13`, `:76-80`: the categories, `--private`, the `private` key);
  - the `koko log` help text (`Sources/KokoCore/ReadModel/KokoCommandHelp.swift:124-128`);
  - `skills/koko/SKILL.md:121-131`: `effect not carried out` is now in the day file, so `koko log --category effects` finds it after the unified log has dropped it.
- [ ] **Tests, written first and seen failing,** reading a temp-folder `EventLogFile` as `Tests/KokoPlatformTests/EventLogTests.swift:8-20` does:
  - a failing restore, driven through `FakeWindowSystem`, writes one `.error` record in category `effects` with the prefix and the summary;
  - a trust grant and a revocation each reach the file;
  - an `EventLog` made for another category writes to the same file;
  - the once-per-window rule, for both notices;
  - `EventLogRecordTests`: a record with and without `private`, and an old line with no key;
  - `EventLogTests.swift:22` and `LiveCommandSocketTests.swift:200`, which pin "only the public part", change to pin the `private` field. D1 changes the behavior they pin;
  - `KokoCommandTests`: `log` without `--private` hides it, `log --private` prints it, `log --private --json` keeps the key. `CommandParserTests`: `--private` on another command is a usage error;
  - the launch line's builder, with full and with missing `AppVersion` fields.

E2E: quick

## Comments

- 2026-12-02: Filed from the MVP cut of the logging audit at 4d54cba0. `Sources/` has not changed since the audit's 1af3eea8, so its line numbers hold. Not built and not reproduced live. Line counts in the ranking are estimates: about 170-200 production lines and 200-230 test lines in about 18 files.
- 2026-12-02: Left out, and still in their Issues:
  - **05:** the `boot-session`, `login-item`, `setup` and `launch` (`SingleInstance`) sites; the D8 sink and the lint fence; the test subsystem; P1-63's `after <ms> ms` and `cancelled`. A cancellation already prints `CancellationError` (`EffectDispatcher.swift:285`), so `cancelled` adds nothing.
  - **01:** `seq`, milliseconds, open enums, the per-file reader and the `settings` field.
  - **02:** all of it.
- 2026-12-02: Known limit. Nothing flushes the day file at quit (`EventLogFile.swift:13-16`), so the quit-timeout line written just before terminating (`Engine+Termination.swift:19`) may not reach the file. Issue 02's bounded quit flush closes this; this Issue does not.
- 2026-12-02: `slow-app-moves` Issue 01 (ready-for-agent) edits the same failure path in the dispatcher. Whichever lands second keeps the other's retry lines and builds on its failure line.
- 2026-12-02: Multiple displays: nothing here depends on a display, and nothing was checked on several.
- 2026-12-02: There is no `work/22/discovery.md`. `work/05/discovery.md` and `work/01/discovery.md` were pre-written for Issues 05 and 01 and cover most of the sites routed here and the launch record. Read them as notes to check, not as this Issue's plan: they assume the D8 sink and Issues 01-04 landed first (an open `Category`, `seq`, the recording test sink, the error-text helper, the quit flush), none of which this Issue has.
