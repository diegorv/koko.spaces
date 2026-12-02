# 45: VS Code focus failure blocks later scenario starts

**What to build:** Diagnose the failed native focus of the suite-created VS Code window and the subsequent inability to acquire a new test window during fresh scenario rebuilds. Preserve strict window/process ownership and report distinct failures rather than guessing a candidate.

**Files:** .scratch/real-e2e/issues/45-vscode-focus-failure-blocks-scenario-rebuilds.md, e2e/native/kh/Windows.swift, e2e/src/drivers/kh.ts, e2e/src/drivers/kh.test.ts, e2e/src/drivers/apps.ts, e2e/src/drivers/apps.test.ts, e2e/scenarios/fixtures.ts, e2e/src/scenarios-test/fixtures.test.ts

**Blocked by:** none

**Status:** wontfix

**Priority:** P2

## Observed evidence

- Class: to classify; harness/native app interaction. Do not claim a Koko product defect without a discriminating reproduction.
- Owner-authorized run `20261126-223342-f30f979`, harness `f30f9795`, app `0.1.940-2820375`, unchanged AW-main layout. Report: `~/Library/Application Support/koko-spaces-e2e/runs/20261126-223342-f30f979/report.md`.
- Build-01's geometry, physical roles, initial numbering and seed checks passed. Day-01 reached step 5, then `kh windows focus 435404 --cap-ms 2000` exited 1 after 2,096 ms at `2026-11-27T01:34:26.468Z`. The process did not time out. The narrative contains `failed: failed`, but not the native focused-window detail.
- The restore registry identifies VS Code pid 17741, lstart `Thu Nov 26 22:34:19 2026`, and suite window 435404. The process was launched by this run. The corresponding event slice is `logs/day-01.events.ndjson`; the process record is in `logs/harness.ndjson`.
- Nine later scenario starts reported zero new VS Code windows titled `vscode-koko-e2e-dev`. The new-window driver requires a new CG ID relative to its pre-open snapshot. Reuse of the surviving folder/window is a hypothesis, not yet a proven cause. The driver refused to guess and closed nothing.
- Recovery quit one suite app, found two already gone, restored files/defaults/windows and retired pending with empty leftovers. No new live operation was performed for diagnosis after the owner was told the PC was free.

## Related evidence

Issue 34 concerned a successful native focus followed by wrong focusedDisplay. Issue 35 concerned a key refused after focus because Electron AX focus was unreadable. This run failed inside native windows focus itself. Inspect those fixes without assuming either cause recurred.

## Acceptance criteria

- [ ] Establish a bounded, owned-window reproduction of the native focus failure, recording AX and CG focus, front PID, target identity and any window replacement; distinguish wrong focus from unreadable focus and product-generated focus changes.
- [x] Retain useful failed-focus diagnostics in the report without exposing unrelated owner content or treating an unverified window as focused.
- [x] Reproduce the next scenario's acquisition after an earlier failed attempt using the production app/registry/fixture flow; determine whether reuse, window replacement or another cause explains zero new candidates.
- [x] Make the justified fix with successful and failing controls, preserving exact ownership, protected-app restrictions, fail-closed ambiguous candidates and cleanup. Do not remove identity checks, close arbitrary windows or merely lengthen a timeout without evidence.
- [ ] Verify any live change only during a separately authorized AFK run; preserve this report and keep later story checks unapproved until they actually execute.

## Comments

- 2026-11-26: Recorded after the AW-main validation. See [the run summary](../archived/real-e2e/work/live-aw-main-20261126/report.md). No runtime fix applied yet.
- 2026-11-27: Diagnostic instrumentation and offline reproduction slice independently approved at `889c3e0`. Numeric failed-focus evidence now reaches the report; the actual focus success rule remains unchanged. A same-folder/same-ID controlled app-driver reproduction and a genuine-new-ID control are recorded, without claiming either explains the real Mac yet. Full suite: Swift 1,771; Bun 598 passed, one native selftest skipped; TypeScript/build/lint and native Swift typecheck passed. The bounded live collector validates both VS Code and the canary against the current run's exact process/window registry and parses both receipt formats. Owner confirmed current AFK availability for that diagnostic. Issue remains in progress pending live evidence and the justified behavior fix; no push.

- 2026-11-27: Live baseline `20261127-080508-7781ede` confirmed two identical folder-open requests retained the same registered VS Code CG/PID identity; native focus itself passed in 68 ms, so the original focus failure remains unclassified. The confirmed rebuild fix is independently approved at `a40ab3f`: same-run project binding, fresh process/window proof and exact supported workspace-title components, with unknown/changed/ambiguous/owner identities refused. Explicit new-window semantics and the original native focus criterion remain intact. Full suite at `b86d14c`: Swift 1,771; Bun 604 passed, one native selftest skipped; TypeScript/build/lint/native typecheck passed. Code delivered locally with no push; status stays ready-for-human and original-focus/live-validation criteria remain unticked. See [reuse delivery](../archived/real-e2e/work/45/reuse-delivery.md).
- 2026-11-28: its fix (27f2446) is NOT on main: it stays on the branches issue/45-native-focus-followup, issue/45-vscode-focus-and-rebuild and issue/45-vscode-verified-fix and in the worktree koko-spaces-github.worktrees/issue-45-vscode-focus-and-rebuild, none of them deleted; the owner closed the Issue as wontfix, and it moved to `.scratch/outdated/` so real-e2e could be archived.
