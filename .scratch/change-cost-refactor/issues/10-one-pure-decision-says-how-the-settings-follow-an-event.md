# 10: One pure decision says how the settings follow an Event

**Status:** wontfix
**Blocked by:** 05, 09

**Closed before it was built, 2026-12-03.** The ticket review measured that this extraction does not pay; the first comment at the end of this file has the numbers. The text below is kept as the record of what was considered.

**What to build:** What the Engine's step works out about the settings after an Event (the variant definitions to mirror, the numbered rules and preferred displays to renumber, the chosen profile to keep) moves into one pure function with its own unit tests. The step calls it once and then does what it says, at the same moments as today: the renumber's save and the core's re-handle before the state write, the variants and profile saves after it. koko behaves exactly as before.

**Order:** waits for `log-architecture-2026-12-03` Issue 04, which moves the log lines out of the same function, and for `bug-audit-2026-12-01` Issues 10 and 14, which change these writes. The status moves to `ready-for-agent` when they are resolved. Then first measure the step with `scripts/health.sh`: if its cognitive complexity is already under 15, close this Issue and Issue 11 as `wontfix` with the number.

Source: [spec](../spec.md), M4. Discovery: [work/10/discovery.md](../work/10/discovery.md), with every input and output of the three pieces, a sketch of the types and the unit test rows.
Decisions:
- The decision lives in the platform module: it names the settings-field type, which is a platform type. Everything else it needs is in the core.
- It returns a patch (which settings values to set), the fields to save before the state write, the fields to save after it, and whether the core must re-handle the rule and profile settings. It does not return a whole settings value: the step suspends during the state write and other code changes the settings meanwhile, so a whole value would overwrite those changes.
- One call per step is enough. The events that renumber and the events that may choose a profile never overlap, and the re-handle changes nothing the variant definitions read.
- The call that saves the variants stays in the step as it is: the save itself decides whether there is anything left to write.
- The two Event policies come from Issue 05's properties.
- The helpers that the Settings window, the command replies and the launch also use are not touched.

## Problem and evidence

At eb97bf0a the three pieces sit at three places in the step, about 25 lines apart, and each reads Engine state directly. Only the step calls the two functions that decide; the renumbering of a rule and of a profile is already pure in the core. Six feature commits changed this part of the step, more than any other part except logging.

## Acceptance criteria

- [ ] **Unit tests first:** the pure function is tested without an Engine, one row per case in the discovery's list, written first and seen failing. They include: nothing changed; a reorder with and without a numbered rule; a delete that drops a rule; a cancelled new workspace (no renumber); changed variant definitions; a chosen profile on an observation; an unlaunched state (no profile save, the case of a1281ea8); a quit.
- [ ] **One decision:** the step holds no comparison of settings with state. It calls the function once and applies the patch, the two saves and the re-handle.
- [ ] **Same moments:** Issue 09's order test is unchanged and green.
- [ ] **Nothing changes:** every existing test is unchanged and green, and the Engine's initializer keeps its parameters.

## Comments

- 2026-12-03: Closed as `wontfix` by the ticket review ([work/10/ticket-review.md](../work/10/ticket-review.md)). Measured with Lizard's cognitive complexity on hand-edited copies of the Engine's file, so the numbers are estimates: the step is 43 today and 40 with Issue 05's two properties; deleting the whole settings part gives 37, so that part is worth about 3; replacing it with this Issue's decision type gives 44, more than today. After Issue 05 the settings part is three statements, each behind a named helper. The decision type would restate a schedule that never changes (rules before the state write, variants and profile after) as data, and need a test for a combination nothing produces. The gate this Issue relied on could not have caught it: `scripts/health.sh` prints no cognitive complexity, and "under 15" would not be reached after log architecture Issue 04 (about 29).
- 2026-12-03: The smaller piece the review offers, not filed: the only real logic in this part is "which workspace number moved", which could be a core query with its own tests. `bug-audit-2026-12-01` Issue 10 rewrites that code; consider it there.
- 2026-12-03: Filed from the spec. The independent evaluation of the spec had named this the step most likely to introduce a real fault.
