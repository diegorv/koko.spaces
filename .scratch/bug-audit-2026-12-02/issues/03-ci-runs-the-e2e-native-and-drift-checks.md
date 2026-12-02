# 03: CI builds the e2e native helpers and runs the drift guard on Swift changes

**What to build:** The CI e2e job builds the native helpers before `bun test`, so the `kh` selftest runs instead of being skipped, and the e2e job also runs when the Swift files its drift guard reads change.

**Blocked by:** None (can start immediately).

Status: needs-triage
Source: bug audit 2026-12-02 (tests area; a second reading confirmed both)

## Problem and evidence

**The kh selftest never runs in CI.** `e2e/src/drivers/kh.test.ts:511-514` skips the selftest when the binary is missing (`test.skipIf(!built)`). The binary is `e2e/.build/kh` (`e2e/src/drivers/kh.ts:35`), which is gitignored. The e2e job in `.github/workflows/ci.yml` (around lines 130-150) runs only `bun test` and the typecheck, never `bun run e2e:build`, and the relay config has no build step either. The live run never calls the selftest (`kh.ts:418` is reached only from tests). So a change to `e2e/native/kh`'s guard tables that does not compile, or that breaks a guard row, passes CI and a relay build, and shows only on the owner's Mac mid-run, after kh may have posted keys to the wrong app.

**The drift guard skips Swift-only changes.** `.github/workflows/ci.yml:49-52` runs the e2e job only for `e2e/**`, the setup and `ci.yml`. `e2e/src/fixtures/fixtures.test.ts` reads Swift files to catch drift: the ones its fixtures name (`:15`; `e2e/src/fixtures/events.ts` and `koko-state.ts` name `Tests/KokoCoreTests/ReadModelTests.swift` and `Sources/KokoPlatform/HUD/LiveHUD.swift`) and `Sources/KokoCore/Command/CommandErrorCode.swift` (`:37`). A pull request that renames a `ReadModelTests` test or adds a `CommandErrorCode` case passes the swift job and skips the e2e job. On `main`, `main.yml`'s `force_all` covers `Sources`, `Package` and `Bundle` changes but not `Tests/**`, and the relay suite runs both before a merge, so the gap is pull requests and Tests-only changes.

## Acceptance criteria

- [ ] The e2e job runs `bun run e2e:build` before `bun test`, on a macOS runner.
- [ ] Under `CI=true`, a missing kh binary fails the selftest instead of skipping it. Locally without the binary it still skips.
- [ ] The e2e job's path filter includes the Swift files the drift guard reads (or `Sources/**` and `Tests/**`).
- [ ] `actionlint` passes.

## Comments

- 2026-12-02: Found by a static audit at `de420a07`. No workflow was run.
