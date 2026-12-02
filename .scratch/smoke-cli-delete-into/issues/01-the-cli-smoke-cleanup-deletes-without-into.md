# 01: The CLI smoke's cleanup deletes its workspace without `--into`

**Status:** needs-triage
**Blocked by:** none

**What is wrong:** `scripts/smoke.sh cli` cannot finish. Its cleanup runs `koko delete id:<n> --yes --display main --json` (`scripts/smoke/cli.py:196`). `koko delete` requires `--into <workspace>`, and the parser answers a delete without it with the usage error "delete needs --into <workspace>" and exit 2 (`Sources/KokoCore/Command/CommandParser.swift:337`). So the delete never reaches koko, the workspace the smoke created stays, and the checks after it ("workspace … is gone", "the main display shows … again") fail.

The 0.5.0 release check recorded 41 passing checks on 2026-11-24 ([release gate](../../archived/cli-evolution/work/release-gate.md), item 9). That build predates the `--into` requirement.

**What to build:** the cleanup's delete names where the windows go, the workspace the smoke returns to (`HOME`), for example `--into id:<HOME_ID>`. The line before it already sends the smoke's window back to `HOME`, so the deleted workspace should be empty either way.

**Files:** scripts/smoke/cli.py, docs/spec/cli.md

- [ ] `scripts/smoke.sh cli` passes on an installed build, with the cleanup's delete answering `changed: true`.
- [ ] `docs/spec/cli.md` (the Evidence paragraph after the agent skill, which says the script fails at its cleanup) records the new run instead.

No `E2E:` line: the change is to a smoke script, not to koko's behavior on the desk.

## Comments
