# Review: 04, an Event declares its traits once, beside the enum

Read at 4b014d58; the cited Sources lines are as at eb97bf0a. Read-only: nothing built or run; `scripts/health.sh` not run.

**Verdict: ready after fixes.** Blocker 0, major 1, minor 4, nit 4.

Verified by reading:
- The Issue's counts are right: 48 kept, 49 not a switch, 3 named-display cases, 4 taken before launch, 3 silent show-all ends.
- `level` stays the same function for every input. `if shownChanged || hadEffects` stays first (`EventLogLine.swift:68`). Then `.kept` gives `.default`, `.quiet` gives `.debug`, and `.quietUnlessDisplaysChanged` decides by `displaysChanged`, exactly as `:70-83` does today. A two-value class would differ only on inputs the Engine never sends (`Engine.swift:473-474`), so three values are right.
- The gate depends on state only through `isLaunched` (`WorkspaceState+Handle.swift:27`), and its case list depends on the case alone. So `if !isLaunched, !event.traits.takenBeforeLaunch { return [] }` is equivalent, with `acceptedFreePlacement = nil` (`:26`) still run before it.
- `announcesShowAllEnded` reads no state (`:251-256`). `namedDisplay` reads the payload (`EventLogLine.swift:310-311`), so the traits must be computed per value.
- No new import: no KokoCore file imports `os`, and `EventLogRecord.Level` has no debug level (`EventLogRecord.swift:79-83`).
- The folder fits: `Event` is "an input to `handle`" (`Event.swift:4`, GLOSSARY "Event") and already states the pre-launch facts (`:91-98`); ADR-0002 is untouched.
- I found no simpler shape: five computed properties would repeat the 53 cases five times.

## Major

**M1. Criterion 1 cannot fail as written, and the discovery plans a different test.**
- Evidence: a test of `event.traits` written before the type exists fails only by not compiling. Discovery step 2 instead adds tests through the readers, seen failing by flipping today's lists. It adds a core traits test only "if the 03 table does not already read the traits" (`work/04/discovery.md:14`, `:46`). Under Issue 03's decisions (no `@testable`, readers only) the 03 table never reads them.
- Two agents would build different tests. The real pin is Issue 03's table.
- Fix, criterion 1: "**Pinned first:** Issue 03's table is green at the base. After the move it is seen red on one flipped value per trait in the new switch (log class, switch, named display, taken before launch, announcement), and each flip is reverted. A core test adds only what that table cannot sample: `switchTo` and `switchToNumber` with `display: nil` name no display, and with a display they name it."
- Drop the reader tests in discovery step 2 that the 03 table already covers.

## Minor

**m1. The Order sentence names the wrong Issue.**
- logging-audit 18 edits `LiveMouseTap.swift`, `Engine+Settings.swift`, `CarbonHotkeyRegistry.swift` and `DragLines.drop` (`logging-audit-2026-12-02/issues/18:7-10`). It does not touch `WorkspaceState+Handle.swift`; the discovery's `18-…md:38` is a drop-line criterion.
- Only log-architecture 02 edits next to the gate, in `handle`'s inout overload (`issues/02:14`, `+Handle.swift:23-26`). That is a two-line text conflict, not a reason to wait.
- The other ready Issues stay clear: log-architecture 03 edits `:71` and `:74`; bug-audit-2026-12-01/01 cites `:47-49`; log-architecture 04 moves the calls of `level` and `processed` but keeps the builders (`issues/04:15`).
- Fix the Problem sentence: "The gate sits just below `handle`'s inout overload, which `log-architecture-2026-12-03` Issue 02 extends; if it has landed, keep its out-parameter resets above the gate."
- Add a Decision: "`level(for:shownChanged:displaysChanged:hadEffects:)` and `processed(...)` keep their signatures."

**m2. "No new folder dependency" cannot be read from the printed report.**
- `--coupling` prints only the 10 strongest edges, the 10 most connected folders and each cycle's 10 weakest edges (`scripts/health.sh:430-478`). The full edge list is only in `.build/coupling/folders.dot` (`:501`), and it needs an index build before and after.
- Fix, criterion 5: "**No new folder dependency:** the new files name no type defined outside `Sources/KokoCore/Events` except `DisplayID`, which `Event.swift:26` already names."

**m3. List the off-preset cases, so the switch can be checked by reading.**
- Issue 03 cannot see the announcement for 36 events, and cannot see a refused event whose sample changes nothing.
- New criterion: "**Same answers:** the cases off their preset are exactly:
  - switch: `switchTo`, `switchToNumber`, `switchToOwnDisplay`, `switchToPrevious`;
  - named display: the display of `switchTo`, `switchToNumber` and `focusDisplay`;
  - taken before launch: `launched`, `setAccordionPadding`, `setWaitingPlaceSettings`, `setPointerFollowsDisplay` (not `appRulesChanged` or `displayProfilesChanged`, which are sent after launch, `Event.swift:99-107`);
  - no announcement: `showAll`, `launched`, `observed`;
  - quiet: `launched`, `parkLanded`, `activated`, `pointer`;
  - quiet unless displays changed: `observed`."

**m4. The trait alone does not make user story 12 true.** A value set before launch survives the launch only because `firstLaunch` and `relaunch` carry the three fields over (`+Handle.swift:289-295`, `+Relaunch.swift:76-82`). Add a Decision: "The trait's doc names those two carry-overs; they stay as they are."

## Nits

- **n1.** Discovery: "the other 47 `.default`" (`:18`) is 48, and "`work/03` is empty" (`:1`) is stale.
- **n2.** The sketch's presets (`:32-35`) and the synthesized memberwise init are internal, so a KokoCoreTests test (no `@testable`) cannot build an expected `EventTraits`. Compare fields, or mark them `package`. Also avoid reusing Issue 03's file name `EventTraitsTests`.
- **n3.** Move the reason in `announcesShowAllEnded`'s doc (`+Handle.swift:247-250`) to the trait's doc. The docs of `handle` (`:4-8`) and `level` (`EventLogLine.swift:59-63`) list cases the switch now owns.
- **n4.** Add a multiple-displays line: "Multiple displays: nothing changes; the named-display trait only reads the payload."

## Blockers, order and size

- `Blocked by: 03` is right. No ready Issue, in this folder or another, adds an Event case.
- Size: two small core files, about 40 lines out of `EventLogLine.swift` and 10 in `+Handle.swift`. It fits one run.
