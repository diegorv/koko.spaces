# 09: A test pins the order of settings saves, state writes and dispatch in the Engine's step

**Status:** ready-for-agent
**Blocked by:** none

**What to build:** A new Engine test file records each settings save, each runtime-state write and each dispatched effect of a step, and compares them with what the code makes a rule, for five situations. The order that ADR-0005 and the settings code rely on becomes a checked fact before anything moves that code. Tests only.

**Order:** builds now, at today's order, so that the Issues about to edit this step (`log-architecture-2026-12-03` 01 to 04) have a net. `bug-audit-2026-12-01` Issue 10 changes the renumber entries of situation (a) on purpose, and Issue 14 may change which saves carry the variants; each updates this file in its own change, where the new order shows as a test diff. The test's comment on (a) names that Issue.

Source: [spec](../spec.md), M4. Discovery: [work/09/discovery.md](../work/09/discovery.md). Review: [work/09/ticket-review.md](../work/09/ticket-review.md), which traces each situation step by step and marks what runs in the step and what runs in a task. Write the expected lists from that trace.
Decisions:
- A new file. The saves and the window calls are recorded through closures the test owns; only the announce and the read of the Engine during a state write need small doubles, nested in the suite. No existing test or support file is edited.
- Saves and state writes are compared as one literal ordered list per situation, each save with its fields. Dispatched effects are not put in that list: each records how many state writes had landed when it was dispatched (after the step's write, except a quit's restores, which come before it). The order between a dispatch and a save that starts in a task is scheduling, and one list would pin it.
- Each list is written from the review's trace before the first run. Each entry carries a comment: a rule (guarded by a deliberate change, below) or incidental but visible in the settings log line. An entry the trace did not predict is explained under `## Comments` before it is pinned.
- Not repeated here: that a state write waits for a settings save still in progress. The variant mirror recovery tests hold a save open and check it.

## Problem and evidence

Today's tests pin that every window call comes after the state write that records it, and that a quit restores before its clean-shutdown write. None pins a settings save against the same step's state write or dispatch. The step makes up to three saves at two different moments.

The trace at eb97bf0a, read and not run: a reorder with a numbered rule saves the rules, then writes the state (the write waits for the save), then saves the variant definitions, which are keyed by number. A variant rename writes the state and then saves the variants. An observation that chooses a profile writes the state, then saves the variants (probably) and then the profile. A launch whose saved profile is the chosen one saves no profile. The step of a quit dispatches its restores, waits for them, writes the state and saves nothing.

Multiple displays: situation (c) is a display change on built displays. The owner has not tested profile choice by hand on two displays.

## Acceptance criteria

- [ ] **Five situations:** (a) a reorder that moves a workspace an app rule names by number; (b) a variant rename; (c) an observation that makes the core choose another display profile; (d) a launch with a saved profile that is not empty and that the displays also choose: no save holds the profile; (e) the step of a quit (the `quit` Event handled by the step, not the Engine's quit call, which may save the variants afterwards). The recorder is cleared only after the setup's saves and effects have settled.
- [ ] **The re-handle comes before the state write:** in (a), on an Engine whose launch was handled by the step without the loop, so the core starts with no rules, the state-file double reads the Engine's core rules during the write and sees the rule on its new number. With rules already in the core this check proves nothing, because the core's own reorder renumbers its copy.
- [ ] **It guards:** each of these deliberate changes is seen failing a test and is reverted: the renumber's save after the state write; the re-handle after the state write; the variants save before it; the profile save before it; the quit's state write before its dispatch; a save added to the quit's step; the launch's rule-settings event added to the events that may save the profile.
- [ ] **Not flaky:** the tests pass 20 runs in a row. Nothing in them depends on how many times a task yields.
- [ ] **No file under `Sources/` changes.** What could not be pinned is written under `## Comments`, with the reason.

## Comments

- 2026-12-03: Filed from the spec. No `E2E:` line: tests only.
- 2026-12-03: Ticket review applied. It was filed to wait for `bug-audit-2026-12-01` Issues 10 and 14; the review turned that round, since the order they will leave is unknown and today's can be checked. Dispatch left the ordered list, the re-handle check got the setup that makes it mean something, and the held-save test was dropped as a repeat.
