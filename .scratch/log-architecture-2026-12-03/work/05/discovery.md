# Issue 05 discovery

Docs-only Issue: the change is the rule text the Issue gives.

## Files that change

- `docs/swift.md:80-81`: SW-28 and its Why line. SW-48 goes right after line 81, before SW-29 (line 82). SW-48 is free (highest id today is SW-47).
- `.scratch/log-architecture-2026-12-03/README.md:40`: the D1 row ends "To be written as SW-48 (Issue 05)"; it becomes "Written as SW-48 (Issue 05)".

## Plan

1. Insert the two lines of the Issue's first criterion verbatim after SW-28's Why line.
2. Edit the README's D1 row.
3. Run `scripts/lint.sh` (and the typecheck, which includes it).

## The conditional examples

At main (f7805df3) neither Issue 02 nor Issue 03 has landed: `git grep` finds no `observationGate` and no `DropReport` in `Sources/`. So the rule names only the examples the Issue writes, and both exist:

- `Eligibility.decision` at `Sources/KokoCore/Eligibility/Eligibility.swift:57`
- `switchTarget(of:)` at `Sources/KokoCore/Workspace/WorkspaceState+SwitchCheck.swift:49`
- `handle`'s inout overload at `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:25`

## Prior-art tests

None: no code changes, no test asserts the text of `docs/swift.md`.

## Risks

- SW-28 must stay byte-for-byte as Issue 20 wrote it (criterion 2): check `git diff` shows only added lines in `docs/swift.md`.

## Defaults taken

- None beyond the Issue's own text; the README edit keeps "(Issue 05)" after "Written as SW-48".
