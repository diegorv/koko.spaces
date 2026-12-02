# 11: kh reports an unreadable window list as unavailable, never as empty

**What to build:** When `kh` cannot read the CoreGraphics window list, it reports "unavailable" instead of an empty list, so the harness neither takes a window nor awards PASS based on a list it never read.

**Blocked by:** None (can start immediately).

Status: ready-for-agent
Original audit number: 10
Priority: owner-prioritized (2026-12-01). The trigger has never been observed on the owner's Mac; the fix is small.

## Problem and evidence

`cgWindows()` (`e2e/native/kh/Windows.swift:42`) does `CGWindowListCopyWindowInfo(...) as? [[String: Any]] ?? []`, so a nil answer becomes a valid empty list, and `kh windows list` (`Windows.swift:235-254`) returns `{"windows":[]}` with exit 0. Every caller then reads "no windows" as fact:

- **Taking a window.** `newWindow` uses the list as its baseline (`e2e/src/drivers/apps.ts:218`, `:222`). With a one-off nil on that read, a restored suite window titled `koko-e2e-B…` looks new, and it is registered and closed instead of the window just created. In practice the victim is a leftover suite Chrome window that `restore.ts:574-583` deliberately leaves open, which may hold owner tabs.
- **Desk checks.** `desk.owner-windows-still` (`e2e/src/oracles/desk.ts:49`, `:79-87`) sees zero windows and passes. This half matters more: it needs only the nil plus a real koko violation in the same step, and it silently hides a koko bug.
- **Input safety checks.** The drag's protected-window check (`topWindow`, `e2e/native/kh/Mouse.swift:134`), `neighbourInFront` (`Mouse.swift:142`) and the Dock-click check (`Mouse.swift:99`) read the same empty list and do not refuse.

Re-run at `b06c2ce9` (e2e/ unchanged since the audit), hermetic fakes: `drivers-inventory-repro.ts` registered and closed window 41 instead of 42; `repro-oracle-inventory.ts` gave PASS/exit 0 for a moved owner window that a healthy read reports FAIL/exit 1.

When nil happens: the SDK header (`CGWindow.h:163-168`) says the call "returns NULL if the caller is not running within a Quartz GUI session or the window server is disabled" (ssh or launchd outside the GUI session, login window, fast user switching, logout). The app itself already maps this nil to "unavailable" (`Sources/KokoPlatform/WindowSystem/WindowListReader.swift:16-22`, Nov 30 issue 03); `kh` does not.

Once `kh` exits 1, the TypeScript side already fails closed: `kh.ts:172-194` throws `KhFailed`, `newWindow` throws before its recipe runs, and `safety/session.ts:293-300` turns a thrown desk read into CHECK rows, which `runVerdict` never counts as PASS. So the fix is native.

Shared rule with [12](12-require-process-inventory.md): **an inventory that could not be read is unknown, never empty.** Different source, files and gate; the two can be built in parallel.

[Discovery](../work/11/discovery.md) · [Investigation and reproduction](../work/evidence/audit_e2e_drivers.md) · [Oracle evidence](../work/evidence/audit_e2e_oracles.md) · [Validation ledger](../work/validation.md)

## Acceptance criteria

- [ ] A pure function maps the CoreGraphics answer: nil → failure, a present empty array → `[]`. `kh selftest` covers both rows.
- [ ] `kh windows list` exits 1 with `window list unavailable` when the answer is nil. A healthy empty list still exits 0.
- [ ] The drag protected-window check, `neighbourInFront` and the Dock-click check refuse when the list is unavailable, instead of passing.
- [ ] Bun test: with a fake `kh` whose baseline `windows list` fails, `newWindow` rejects before its recipe runs; nothing is registered and nothing is closed (old window 41 `koko-e2e-B.tab`).
- [ ] Bun test through production `main` with FakeMac: an owner window moved while a desk sample's `windows list` fails gives CHECK on `desk.owner-windows-still`; the run is never PASS and exits non-zero.
- [ ] Controls: a healthy empty baseline followed by new window 42 registers 42; with old window 41 and new window 42 and healthy reads, only 42 is registered and closed.

Checks: `cd e2e && bun test && bun run typecheck`, plus `kh selftest`. The selftest row is the only test that starts red; the bun tests guard the TypeScript side against regressions, since a TS test cannot see the nil mapping.

No `E2E:` line: this changes only the harness. A live run cannot produce the nil.

## Comments

- 2026-12-01: Audited at 8a893529923ce3ef7d343f73a1893a4cae272249. Reproduction uses synthetic inputs or temporary files. No product fix or live E2E was performed.
- 2026-12-01: Owner approved the fourteen-ticket breakdown and publication in the conversation ("Publicar os 14 tickets").
- 2026-12-01: Refined after an independent ticket review and a discovery pass that re-ran both reproductions at `b06c2ce9` and prototyped the native fix (2 files, +16/-1; `kh selftest` 287/0; 64 related bun tests green; then discarded). Scope shrunk to the native reader plus the three native safety checks that read the same list; no TS call-site change and no recovery/cleanup redesign. Owner prioritized this ticket with 01, 03 and 12; implementation not started.
