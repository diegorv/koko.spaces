# 04: Replies say which modes ended

**Status:** ready-for-agent

**Blocked by:** 03

**What to build:** See `../spec.md`, owner decision 4 (2026-11-25). Today a reply says `changed: false` or `focusOnly: true` when the command ended build mode or re-asserted the desk (`CommandResolver.swift:71-74`, `Engine.swift:450-458`; `docs/spec/cli.md:585` "Ending build mode alone keeps changed: false"). From now on every mutation reply has `ended`: the modes and prompts the command ended, in order, from `"showAll"`, `"buildMode"`, `"namePrompt"`, `"templatePrompt"`, `"variantPrompt"` (`[]` when none); `changed` is true when `ended` is not empty; `focusOnly` is true only when the focus moved and nothing else changed.

Multi-display: modes are per desk; Engine tests on fixture A. Not hand-checked on two monitors.

- [ ] `CommandReply` gains `ended: [String]` (sorted keys like the rest; CommandReplyTests round trip), filled from the state before and after the event in the Engine (as `refine` does), dry run included.
- [ ] Tests: `koko show-all --off` → `ended: ["showAll"]`, `changed: true`; a switch on the build display → `["buildMode", "namePrompt"]` when the prompt was open; `koko focus` → `ended: []`, `focusOnly: true`, `changed: false` (EngineRequestTests).
- [ ] Help (one paragraph), `docs/spec/cli.md` (reply section; drop the "Ending build mode alone keeps changed: false" rule), `skills/koko/SKILL.md` (read `ended`), e2e driver's reply reader (typed read) and one driver test.
- [ ] `swift test`, `cd e2e && bun test && bun run typecheck` pass.
