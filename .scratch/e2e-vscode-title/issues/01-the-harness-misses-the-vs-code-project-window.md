# 01: Clean up VS Code when the harness cannot find the project window

**Status:** needs-triage
**Blocked by:** none

When `newWindow` starts VS Code and finds no matching project window, it throws before registering the new process for teardown. The next scenario sees the process as the owner's and refuses to open its project. The failure path is in [the app driver](../../../e2e/src/drivers/apps.ts).

The original title mismatch is fixed. The harness accepts `Welcome — vscode-koko-e2e-dev`, and live run `20261202-052041-828d12e` got past VS Code startup. Cleanup is still open when the harness cannot identify the project window.

- [ ] A harness self-test starts VS Code with no instance running and no matching project window. Window lookup fails, teardown quits the process the suite launched, and the next scenario can open its project.
- [x] A harness self-test accepts `Welcome — vscode-koko-e2e-dev` as the project window.
- [x] The harness tests and typecheck passed for the title fix (see the run recorded below).

E2E: displays-01, zones-01

## Comments

- 2026-12-02: opened from preferred-display-switch Issue 01's live sign-off. VS Code 1.148.0; the title read with agent-desktop `list-windows --app Code` while the window was left open.
- 2026-12-02: runs `20261202-050105-828d12e` and `20261202-051124-828d12e` on koko 0.2.709-0354a05 both failed before any scenario checks. The first scenario could not match `Welcome — vscode-koko-e2e-dev`. The next refused to open a project in the VS Code process left running. The owner's settings had no `window.title` override. Both runs also reported a `koko-defaults` read-back mismatch even though the exported keys matched the backup. The pending restore stages required manual resolution.
- 2026-12-02: `showsProject` now accepts `[editor — ]folder` with or without the trailing ` — Visual Studio Code`; two tests in `e2e/src/drivers/apps.test.ts` (the matching table and a new-window test) failed before the change. `bun test`: 619 pass; typecheck passes. The next run (20261202-052041-828d12e) got past VS Code and stopped at `no Claude window in koko state` (see `.scratch/late-first-window/issues/01-a-running-apps-first-window-is-not-tracked.md`). The leftover-VS Code criterion is still open.
- 2026-12-02: the `koko-defaults` restore failure is now its own Issue, `.scratch/archived/e2e-defaults-restore/issues/01-the-restore-compares-koko-s-defaults-by-their-bytes.md`: the restore compares the export's bytes, and `defaults export` does not keep the key order. This Issue keeps the leftover-VS Code criterion.
