# 04: An Event declares its traits once, beside the enum, and the five lists read them

**Status:** ready-for-agent
**Blocked by:** 03

**What to build:** The core gets one exhaustive switch from an Event to a small traits value: its log class, whether it is a switch, whether the unlaunched core takes it, whether it announces that show all ended, and the display it names. The log line builder's level, switch and named-display lists and the reducer's pre-launch gate and show-all announcement read the traits and keep no case list of their own. Adding an Event then means answering these questions once, in one place the compiler checks. koko logs and behaves exactly as before.

Source: [spec](../spec.md), M2. Discovery: [work/04/discovery.md](../work/04/discovery.md), with the readers in full and a sketch of the type.
Decisions:
- `Event` stays one flat enum. The traits are computed per Event value, because the named display comes from the Event's payload.
- A few presets (a user intent, a switch, a report from macOS, a setting taken before launch) keep the switch to one line per case.
- The log class is a core enum with three values (always kept, quiet, quiet unless the displays changed). The log line builder turns it into a level together with what it already takes (the shown workspaces changed, the Event had effects). The core does not import the log's level type.
- The new files name only `Event`, the display id and their own types, so the Events folder gains no dependency.
- No `family` value: nothing would read it.
- The log text (`kind`) and the other case lists in the platform (the Engine's two policies of Issue 05, the action lines, the switch and front-window checks) are not touched.

## Problem and evidence

At eb97bf0a three of the five lists use `default:` over `Event`, against SW-40: the named display, the pre-launch gate and the show-all announcement. The level and switch lists are exhaustive but each repeats nearly every case (48 kept, 49 not a switch). The pre-launch gate sits next to lines that `log-architecture-2026-12-03` Issue 02 and `logging-audit-2026-12-02` Issue 18 edit; if either has landed, the gate has moved.

## Acceptance criteria

- [ ] **Unit test first:** a core test for the traits of one Event per preset and of each Event that departs from its preset, written first and seen failing.
- [ ] **One switch:** the core has one exhaustive switch from `Event` to its traits, with no `default:`.
- [ ] **Five readers:** the level, switch and named-display lists of the log line builder and the reducer's pre-launch gate and show-all announcement read the traits. None of them lists Event cases.
- [ ] **Issue 03's table is unchanged and green**, and so is every other existing test.
- [ ] **No new folder dependency:** `scripts/health.sh --coupling` shows no new edge out of the Events folder.

## Comments

- 2026-12-03: Filed from the spec. No `E2E:` line: nothing changes on the desk or in the log.
