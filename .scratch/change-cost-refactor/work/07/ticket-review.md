# Review: 07, the invariants become one function per group, under a replay net

Read at 5e9bd80e (`Sources/` and `Tests/` are unchanged since eb97bf0a). Nothing was built or run. I ran Lizard 1.26.1 `-Ecognitive` on the file and on a scratch copy cut into the Issue's groups.

**Verdict: ready after fixes.** Drop the replay, fix the complexity criterion and pin the shape of the pinning test. Without the replay this is one Issue of the right size; with it, it should be two.

## Major

**M1. The replay guards nothing this Issue changes, and its fixture costs every reducer feature until Issue 12.**
- `handle` never calls `invariantViolations`. In `Sources/` its only caller is `Engine.swift:607`, which writes log lines. The split is guarded by the pinning test alone.
- The replay's real users are 08 (ten one-line reads) and 12. Issue 12 waits for 04, 08 and log-architecture 02 and 03.
- In the meantime, ready-for-agent Issues change reducer outcomes: `bug-audit-2026-12-01` 01 (Show All and Quit restore more windows) and 03, and `bug-audit-2026-11-30` 09 (`cancelNewWorkspace`). Each would regenerate the fixture, and a regenerated SHA-256 gives its reviewer nothing to check.

Fix: remove the replay from this Issue: its title, What to build, the first two Decisions and the first two criteria. Also remove "Issue 07's replay" from 08's last criterion, and from 12's What to build and its last two criteria. If the owner wants the net, put this in 12 in their place:
> - [ ] **Replay at the base:** before the first source change, an uncommitted test writes, per seed 1, 42 and 20_261_117 over the 1,000 steps of `RandomSequenceTests.run`, the encoded state and each step's effect text to a file outside the repo. It runs at the base and after each commit, always with `SWIFT_DETERMINISTIC_HASHING=1`, and the files are identical. The result goes under `## Comments`. Neither the test nor the file is committed.

**M2. "Stability across processes is not shown yet" is wrong in a way that matters.** Swift seeds each hash table by its storage address unless `SWIFT_DETERMINISTIC_HASHING` is set (swiftlang/swift `stdlib/public/core/HashTable.swift`, `hashSeed(for:scale:)`; the variable is in `stdlib/public/runtime/EnvironmentVariables.def`). So the two runs of `RandomSequenceTests.swift:6-14` already iterate dictionaries in different orders, and their final states compare equal. They compare states, not effects.

I read the unsorted loops: `Switch.swift:257, :325`, `Delete.swift:65`, `Send.swift:184`, `Activated.swift:114`, `Variants.swift:47`, `DisplayChange.swift:128, :170`, `Accordion.swift:94, :119`, `Pointer.swift:182`, `Fill.swift:252`, `Observed.swift:234`. Each either writes per key or is sorted or min-by-key before it decides an effect or an id. The encoded state is stable too: every persisted dictionary key is `CodingKeyRepresentable` (`IdentifierCodingKey.swift`), and the encoder sorts keys (`RuntimeStateCodec.swift:66`).

What remains is effect order, which nothing compares today; a toolchain change in `Int.random(in:using:)` or in the default `"\(effect)"` text; and a field added to an effect's payload. If the replay stays, replace the Problem's second paragraph with those facts.

**M3. The complexity criterion cannot be met by the split the Issue prescribes.** Lizard gives 117 for the whole function today. The contiguous ranges, cut unchanged, measure: desk 7, membership 7, placements 3, visibility 34, numbers 5, variants and seats 44, waiting places 17. Measured alone, 4-5 is 25, 11 is 19 and 12 is 25. So three of the seven take the escape clause, and the criterion decides nothing. `scripts/health.sh` prints no cognitive complexity either. Replace with:
> - [ ] **One function per group:** `invariantViolations` only concatenates the seven group functions, each a pure move of today's lines. The cognitive complexity of each, from `lizard -l swift -Ecognitive Sources/KokoCore/Workspace/WorkspaceState+Invariants.swift`, is recorded under `## Comments`. Expected: none over 44.

Getting under 15 means helpers per window or per arrangement. That is a design choice two agents would make differently. If the owner wants it, the Issue must name the helpers.

## Minor

**m1. The pinning test's shape is open.** If each state breaks one invariant, no list shows the order of the groups, and "a swap of two groups" cannot fail. Within a group, order follows dictionary iteration (`Invariants.swift:15, 26, 30, 40, 49, 61, 73, 94, 100, 117, 158-159, 170, 200`), so two violations from one loop make a literal list flaky. Replace the criterion's first sentence with:
> One state breaks all 13 invariants, with at most one violation from each loop over a dictionary or set, and the test compares its full ordered list, text included, with a literal list. Further states pin the other detail strings, one violation each. It passes at the base, is seen failing when two blocks of today's function are swapped, and is committed as `test:` before any change to `Sources/`.

**m2. If the replay stays anyway, it needs its own Issue,** and four gaps must be closed:
- The step count: the discovery uses the 1,000 steps of `run`.
- The record mode reads an environment variable in a test. None does today, and that is allowed outside KokoCore (SW-43).
- Recording twice means running `scripts/test-file.sh` twice, which gives two processes.
- The discovery's planned deliberate break, `Switch.swift:261`, sits in code `bug-audit-2026-11-30` 09 rewrites.

## Nit

- The discovery says `activeArrangements` (`:56-58`) is shared by groups 3 and 6. Only 6 calls it (`:100`); 3 inlines the same test (`:59`).
- Comments: "No pending Issue edits the invariants file or the random tests" holds for ready-for-agent Issues only. `zone-layout-editor` 03 (needs-triage) lists both.

## Verified by reading, and not

These ranges match the code: 1 `:13-35`, 2 `:37-52`, 3 `:54-64`, 4-5 `:66-88`, 6 `:90-105`, 7-10 `:107-134`, 11 `:136-165`, 12 `:167-183`, 13 `:185-209`. So do the shared `workspaceIDs` (1, 13), `configuration` (3, 6), `connected` (1, 8, 10), the order test at `InvariantTests.swift:518-523` and the dedupe by value at `EventLogLine.swift:143-149`. I did not check every reducer loop for order dependence, and I did not run a replay.
