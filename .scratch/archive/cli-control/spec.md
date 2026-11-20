# CLI control

Status: needs-triage

Thin on purpose: it gets Issues after the CLI-prerequisites batch (E14), which shapes the contracts this builds on. The order after mvp-01-hardening is MVP 02 (E13), the template-with-apps slice (`.scratch/archive/mvp-02-templates-with-apps/`), the CLI-prerequisites batch, this CLI from v1 to v3, then MVP 03 (roadmap decisions 9a and 9-order). Until MVP 03, koko and so the CLI act on the main display only. The ids E1-E22 name the owner's answers in `/Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/new-folder/plan-2026-11-19/owner-decisions.md`, D1-D5 those in `/Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/new-folder/cli-review-2026-11-19/owner-decisions.md`, and "roadmap decision n" answer n in `/Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/new-folder/roadmap-review-2026-11-19/owner-decisions.md` (all outside this repository, on the owner's machine). The research behind it, with the command maps of AeroSpace, yabai and Plonk, is in [discovery.md](discovery.md). The status bar's bridge (`.scratch/bar-bridge/`, ADR-0009) runs ahead of this order; its desk projection and change notification are pieces this CLI can reuse.

## Problem Statement

The user wants to open a Claude Code session and ask it to arrange a workspace. Today the only ways to drive koko are its hotkeys, its menu and dragging windows. An agent can do the job only by reading `state.json`, synthesising key presses and dragging with scripts, which the release gate showed is fragile: macOS ignores synthetic ⌘Tab and ⌘Space, a launcher panel loses keys, a drag lands on a toolbar button. Scripts and launchers (Raycast, Shortcuts) have the same gap.

## Solution

A `koko` command shipped inside the app bundle talks to the running app over a per-user Unix socket. Reads return a stable JSON snapshot of the state. Every command becomes an `Event` on the Engine's serial loop, like a hotkey, and gets a structured reply: changed or no-op, the affected ids, the new revision, or an error code with the valid choices. A Claude Code skill teaches an agent the loop: read the state, plan, dry-run, act with the revision it read, verify. An MCP server can come later as a thin client of the same socket.

## User Stories

1. As the user, I want to ask a Claude Code session to arrange a workspace and have it read koko's state and act on it through commands, so that I do not drag windows myself.
2. As an agent, I want one call that returns the whole state as JSON with stable ids (workspace id, window key, zone id), so that I can plan without guessing.
3. As an agent, I want each command to say whether it changed anything, what it affected and the new revision, or why it was refused with the valid choices, so that I can verify and recover.
4. As an agent, I want a dry-run of any command and a revision guard (`--if-rev`), so that I can check a plan before it moves windows and not act on a state that changed under me.
5. As the user, I want deleting a workspace from the CLI to need an explicit `--yes`. No command needs a Claude Code `ask` rule or the agent to ask me first: none of them is serious enough (roadmap decision 11, which supersedes D4).
6. As a script or launcher, I want `koko switch 2` and the other commands with text output and stable exit codes, so that Raycast or Shortcuts can call them.
7. As an agent, I want to put a named window in a zone of a workspace, not only the front one, so that I can arrange windows that are not focused.

## Implementation Decisions

- **Transport**: a per-user Unix domain socket in koko's Application Support folder (`dev.diegorv.koko-spaces`), in a 0700 directory with a 0600 socket and a peer uid check; never `/tmp` and never a TCP port. Newline-delimited JSON with a protocol version in every request and reply, and the app build in every reply. The listener starts after the single-instance check and is not a trust-gated service: reads answer while koko is untrusted, mutations are refused then. The socket plumbing may be ported from AeroSpace under ADR-0008 (MIT, with notice). Record this in an ADR.
- **Client**: a SwiftPM executable `koko` in `Contents/MacOS`, linked onto `PATH` by the install script. A small wire module (Foundation only) holds the request and reply types and the argument parser, so `--help` and usage errors work without the app. Text output by default, `--json` for the raw reply. Exit codes: 0 ok (no-op included), 2 usage, 3 not found or ambiguous, 4 refused, untrusted or busy, 5 revision conflict, 69 app not running; the JSON error code is the real contract.
- **Read model**: a pure, Codable snapshot in KokoCore built like `StatusMenuModel`, never the runtime-state file schema: protocol and app version, revision, ready and trust, native tiling, busy, the desk, displays, workspaces (id, number, name, members, the current configuration's zones with ordinal, fraction and frame, placements), windows (key, app, cg id, title opt-in, workspace, visibility, frame), templates. JSON null, never sentinel strings; lists always arrays. "Changed" and the revision come from comparing snapshots, not raw state, whose transient fields (focus history, eligibility, drag) change on every focus. The bar bridge's `BarSnapshot` (`.scratch/bar-bridge/`, ADR-0009) is a subset of this model and its compare-before-post is where the revision can start: the read model extends it rather than standing beside it. Once `koko state` serves the bar, `snapshot.json` and its writer can go; the `deskChanged` notification stays, as the bar's only push.
- **Commands**: a pure resolver in KokoCore turns a command into events or an error code, checking up front what the reducer refuses silently today (unknown workspace, refused delete, blank name, prompt open, unknown template, untrusted, drag in progress).
- **Phases**:
  - v1, read only: `ping`, `version`, `state [--fields]`, `workspaces`, `windows`, `displays`, `zones`, `templates`; then `watch [--since REV]`, a JSON-lines stream of `{rev, what}`.
  - v2, existing events: `switch <selector>`, `new [--name]`, `rename`, `delete --yes`, `build on|off`, `template`, `save <name>`, `show-all`, `send-front`; `--dry-run` and `--if-rev` on every mutation. `template` applies a user template with its apps (D1) by the rules of the template-with-apps slice, and `save` saves the active workspace as a user template, so the CLI starts with both (roadmap decision 9-order).
  - v3, new events: send a window by key to a workspace, place a window in a zone or at a free frame (reusing mvp-02-apps-come-back #05's place event), swap two placements, focus a window, a template for a non-active workspace, create a workspace without the prompt, and `apply plan.json` as one all-or-nothing transaction.
- **No launches (D2)**: the agent arranges only windows that are already open; no command launches an app. That includes a `switch` or template apply into a workspace whose closed-app policy is reopen: the hotkey switch launches its missing apps, the CLI does not, by design (roadmap decision 2).
- **Agent surface**: a Claude Code skill with the loop and its rules (address by id, check trust and ready first, re-read after a template change because zone ids change) and the settings it needs (allowing `koko *`, the socket path in `sandbox.network.allowUnixSockets`). No command goes through a Claude Code `ask` rule (roadmap decision 11, which supersedes D4). No rule keeps the agent's own terminal on screen: the owner accepts that risk and recovers with a hotkey (D5). MCP later, when a client other than Claude Code matters.
- **Verify gap**: a reply comes after the state is written, not after the windows land, because effects run after the write and are not awaited. A window left at its park point is only logged (mvp-01-hardening #03), and the read model has no field for it. So an agent's verify step can report success for a window that never moved; the skill says so. Whether to close the gap is an open question below.

## Prerequisites (the CLI-prerequisites batch)

The CLI-prerequisites batch, a separate batch after MVP 02 and the template-with-apps slice and before this CLI's own Issues (E13, E14; roadmap decision 9-order), puts these contracts in place:

- One way in for every input: hotkeys, menu, drag and later the CLI all produce `Event`s; no input changes the state another way.
- A request/reply path on the Engine (`perform(_:) async -> outcome` on the same loop, answered after the state is written), next to today's fire-and-forget `send`.
- A pure read-model projection of the state, separate from the runtime-state codec, with clear owners for each part of the state.
- A revision counter and an observer hook on the Engine.
- `perform` and the revision counter come after audit A, the event-ordering and reconciliation decision brief (D3). The owner reads the audit in `/Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/new-folder/plan-2026-11-19/` as audit A, so D3 is met and both are built in this batch (roadmap decision 10).
- A switch knows where it came from, so that a CLI `switch` or template apply into a reopen workspace launches nothing while the hotkey switch still does (D2, roadmap decision 2).

## Out of Scope

- Tiling-tree commands and direction addressing.
- Saved and relaunched workspaces, and global zone sets (Plonk's model).
- Config files, rules and signals that run shell commands.
- A URL scheme as an agent path. A `koko://switch?number=N` scheme for launchers already exists (bar bridge, ADR-0009); it stays a launcher path and grows no agent commands.

## Open questions

- [OQ-12] "Only drops change a placement": is an explicit `koko place` a user intent like a drop?
- Does `new` from the CLI keep the name prompt and build mode, or create the workspace directly?
- Are window titles in the read model opt-in, shown, or redacted? They go into the model's context.
- Are commands refused (`busy`) during a drag or a pending desk re-assert, or queued?
- Workspace selector grammar: are all-digit names allowed, and which words are reserved?
- Do CLI-driven switches show the HUD?
- Is an exclusive-agent mode needed (Plonk), or is one writer enough?
- The default reply comes after the state is written. Is the verify gap closed by `--wait` (a reply after the effects land), by a stuck-window field in the read model, or left as the stated limit?
- Under D2, a v3 `apply` plan item that names an app with no open window: is it refused, or does it leave a missing member?
- `windows[].workspace` is singular, while MVP 04 lets a window sit in several workspaces: does it become `workspaces`, or is it dropped, since `workspaces[].members` gives the keys?
