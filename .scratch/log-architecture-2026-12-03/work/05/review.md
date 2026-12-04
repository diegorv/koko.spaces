VERDICT: APPROVED

Reviewed `git diff main...HEAD` (main at f7805df3; commits 0f345281, debe91d7) in the worktree.

## Acceptance criteria

- [met] `docs/swift.md` has, after SW-28 and its Why line: — `docs/swift.md:82-83` holds SW-48 and its Why line directly after SW-28's Why line (`:80-81`). I took lines 26-27 of the Issue, stripped the two-space indent, and ran `diff` against the two SW-48 lines from `docs/swift.md`: exit 0, so the text matches exactly. On the conditional: `git grep -n 'observationGate\|DropReport' main -- Sources` and the same grep at HEAD both find nothing, so neither Issue 03 nor Issue 02 has landed. The examples therefore correctly name only `Eligibility.decision` (`Sources/KokoCore/Eligibility/Eligibility.swift:57`, `package func decision`) and `switchTarget(of:)` (`Sources/KokoCore/Workspace/WorkspaceState+SwitchCheck.swift:49`). The inout overload of `handle` that the rule names exists (`Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:25`).
- [met] No other rule changes, and SW-28 is left as `logging-audit-2026-12-02` Issue 20 wrote it. — `git diff main...HEAD --numstat` shows `2 0 docs/swift.md`: two lines added and none removed, so SW-28 (`:80-81`) and every other rule are byte-for-byte unchanged. `grep -n 'SW-4[0-9]' docs/swift.md` shows that no SW-48 existed before, so the id is new and unique.
- [met] The README of this folder says in its D1 row "Written as SW-48". — `.scratch/log-architecture-2026-12-03/README.md:40` now ends "Written as SW-48 (Issue 05)" where it said "To be written as SW-48 (Issue 05)". It is the only line of the README the branch changes.
- [met] `scripts/lint.sh` passes. — I ran `relay timeout 540 sh -c 'swift build --build-tests && scripts/lint.sh'` at HEAD: exit 0 ("Build complete!", and lint printed nothing).

## Checks

- Typecheck (`swift build --build-tests && scripts/lint.sh`): run by this review at HEAD, exit 0.
- Tests: I cited 0 test files from relay records and ran 0. The branch changes no Swift, TypeScript or script file; it touches only `docs/swift.md` and `.scratch/`. `grep -rn 'swift\.md\|SW-48\|SW-28' Tests e2e scripts` finds only a doc comment (`Tests/KokoCoreTests/InvariantTests.swift:474`), so no test reads or asserts the changed text. My test verdict rests on there being no test file that is affected. The full suite is the ship driver's to run.
- The runner stopped no command at its bound (no exit 124).
- Worktree is clean (`git status --short` empty before this review file).
- Scope: 3 files: `docs/swift.md`, the README's D1 row, and `work/05/discovery.md` (a workflow record). There is no scope creep.

## Findings

None.

Not checked: the Why line's claim that "a KokoCore test ties each such query or value to what the rule does" is the Issue's verbatim text, not something this Issue builds. I did not verify that such tests exist today for `Eligibility.decision` and `switchTarget(of:)`. Ordering risk: if Issue 02 or 03 merges to main before this one, the conditional in the first criterion asks for `observationGate(for:)` and/or `(DropReport)` to be added at merge time.
