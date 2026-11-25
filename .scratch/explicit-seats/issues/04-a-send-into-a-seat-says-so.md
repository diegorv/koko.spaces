# 04: A send into a seat says so

**Status:** ready-for-agent

**Blocked by:** 03

**What to build:** See `../spec.md`, owner decision 5 (2026-11-25). A send (hotkey or `koko send`) into a workspace that seats the window's app puts it in the seat's zone (`WorkspaceState+Send.swift:105-113`); that stays, but today nothing says it. From now on the send announces "zone <n> (seat)".

Multi-display: the target can be shown on either display or hidden; core tests on fixture A. Not hand-checked on two monitors.

- [ ] Core: a send that places the window by its app's seat returns `.announce("<app> went to zone <n> (seat) of <workspace name>")`, with the zone's number; no announce when no seat placed it (core tests for a shown and a hidden target).
- [ ] Reply: the announce is in `messages` once (EngineRequestTests, real run and dry run); with explicit-cli 08's "moved to <display>" announce, both lines appear.
- [ ] Docs: `docs/spec/send-and-hotkeys.md`, `docs/spec/cli.md` (`koko send` reply), `skills/koko/SKILL.md` (send into a seat).
- [ ] `swift test`, `cd e2e && bun test && bun run typecheck` pass.
