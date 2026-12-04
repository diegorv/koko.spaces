# 04: An Event declares its traits once, beside the enum, and four lists read them

**Status:** ready-for-agent
**Blocked by:** 03

**What to build:** The core gets one exhaustive switch from an Event to a small traits value: its log class, whether it is a switch, whether the unlaunched core takes it, and whether it announces that show all ended. The log line builder's level and switch lists and the reducer's pre-launch gate and show-all announcement read the traits and keep no case list of their own. Adding an Event then means answering these questions once, in one place the compiler checks. koko logs and behaves exactly as before.

Source: [spec](../spec.md), M2. Discovery: [work/04/discovery.md](../work/04/discovery.md), with the readers in full and a sketch of the type. Review: [work/04/ticket-review.md](../work/04/ticket-review.md).
Decisions:
- `Event` stays one flat enum. The traits are computed per Event value.
- A few presets (a user intent, a switch, a report from macOS, a setting taken before launch) keep the switch to one line per case.
- The log class is a core enum with three values (always kept, quiet, quiet unless the displays changed). The log line builder turns it into a level together with what it already takes, and its level and processed-line functions keep their signatures. The core does not import the log's level type.
- The new files name only `Event`, the display id and their own types, so the Events folder gains no dependency.
- A setting taken before launch survives the launch only because the launch and the relaunch carry those fields over. The trait's doc names the two carry-overs; they stay as they are.
- The reasons written today in the doc comments of the four lists move to the traits' docs.
- No `family` value: nothing would read it.
- The log text (`kind`) and the other case lists in the platform (the Engine's two policies of Issue 05, the action lines, the switch and front-window checks) are not touched.

## Problem and evidence

At eb97bf0a three of the five lists use `default:` over `Event`, against SW-40: the named display, the pre-launch gate and the show-all announcement. The level and switch lists are exhaustive but each repeats nearly every case (48 kept, 49 not a switch). The gate depends on the state only through whether it is launched, so it can be a trait.

The gate sits just below the part of `handle` that `log-architecture-2026-12-03` Issue 02 extends. If that has landed, keep its resets above the gate. That is a small text conflict and no reason to wait.

Multiple displays: nothing changes. The named-display trait only reads the Event's payload.

## Acceptance criteria

- [ ] **Pinned first:** Issue 03's tables are green at the base. After the move they are seen red on one flipped value per trait in the new switch (log class, switch, taken before launch, announcement), and each flip is reverted. A core test adds only what those tables cannot sample.
- [ ] **One switch:** the core has one exhaustive switch from `Event` to its traits, with no `default:`.
- [ ] **Same answers, checkable by reading:** the cases off their preset are exactly these. Switch: `switchTo`, `switchToNumber`, `switchToOwnDisplay`, `switchToPrevious`. Taken before launch: `launched`, `setAccordionPadding`, `setWaitingPlaceSettings`, `setPointerFollowsDisplay`, and not the rule-settings or display-profiles events, which are sent after launch. No announcement: `showAll`, `launched`, `observed`. Quiet: `launched`, `parkLanded`, `activated`, `pointer`. Quiet unless the displays changed: `observed`.
- [ ] **Four readers:** the level and switch lists of the log line builder and the reducer's pre-launch gate and show-all announcement read the traits. None of them lists Event cases. The builder's `namedDisplay` list, if it still exists at the base, is left as it is: `log-architecture-2026-12-03` Issue 10 deletes it.
- [ ] **No new folder dependency:** the new files name no type defined outside the Events folder except the display id, which `Event` already names.
- [ ] **Nothing changes:** Issue 03's tests and every other existing test are unchanged and green.

## Comments

- 2026-12-03: Filed from the spec. No `E2E:` line: nothing changes on the desk or in the log.
- 2026-12-03: Ticket review applied: Issue 03's tables are the pin (a test of a type that does not exist yet can only fail to compile), the off-preset cases are listed so the switch can be checked by reading, and the dependency criterion no longer relies on `scripts/health.sh --coupling`, which prints only the strongest edges.
- 2026-12-03: The named display is not a trait. The owner chose on 2026-12-03 to drop the processed line's ` not connected` marker, and `log-architecture-2026-12-03` Issue 10 deletes the builder's `namedDisplay` list. This Issue therefore builds four traits and moves four readers, and the named-display parts of [work/04/discovery.md](../work/04/discovery.md) no longer apply. Either landing order works.
