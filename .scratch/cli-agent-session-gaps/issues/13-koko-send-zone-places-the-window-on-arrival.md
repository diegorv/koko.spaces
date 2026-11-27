# 13: `koko send --zone` places the window on arrival

**What to build:** To lay out a workspace on 2026-11-27, the agent ran a template, then a `send` per window, then a show, then a `zone --seat` per window. A send into a hidden workspace leaves the window `free` (`WorkspaceState+Send.swift:142-144`), and `zone --window` refuses a hidden workspace on purpose ("a zone of a layout nobody sees would not show the result", `docs/spec/cli.md:219`). With this Issue, `koko send <ws> --window <key> --zone <n>` places the window in zone n of the target's layout on arrival, also when the workspace is hidden. The window lands there when the workspace is shown.

**Files:** Sources/KokoCore/Workspace/WorkspaceState+Send.swift, Sources/KokoCore/Events/Event.swift, Sources/KokoCore/Workspace/WorkspaceState+Membership.swift, Sources/KokoCore/Command/CommandParser.swift, Sources/KokoCore/Command/CommandRequest.swift, Sources/KokoCore/Command/CommandResolver.swift, Sources/KokoPlatform/Engine/Engine+ReadModel.swift, Sources/KokoCore/ReadModel/KokoCommandHelp.swift, Tests/KokoCoreTests/SendTests.swift, docs/spec/cli.md, skills/koko/SKILL.md

**Blocked by:** none

**Status:** wontfix

**Notes:**

- The model allows it. `Placement.zone(id:display:)` can belong to a hidden member, and the seat path already records such a placement and restores into it on the next switch. `moveMember` writes the placement into the current configuration's active variant only. Other variants and configurations place the window when activated.
- The zone is counted in the target's current-configuration layout, as the seat line counts it. An explicit `--zone` wins over a seat, and it records no seat.
- Workaround with no code, already covered by Issue 01's recipe: `koko seat <bundle> <n> --workspace W`, then `send`. It is per app and it edits the variant persistently.
- Risk: the layout counted now may not be the one the next display shows, for example after a display change before the switch.

**Owner decisions, 2026-11-27:**

- Not built. The seat recipe (`koko seat` then `koko send`, in the skill from Issue 01) covers it, and the spec refuses a zone in a layout nobody sees on purpose.

**Questions that were asked:**

1. May a send place a window in a zone of a layout nobody sees? That reverses the stance of `cli.md:219` for sends only.
2. Worth building now, or rely on the seat recipe?

- [ ] Test first, in `SendTests`: a send into a hidden workspace with zone 2 stores `.zone`, and a switch then restores the window into zone 2.
- [ ] Test first: a zone beyond the layout gives `no_such_zone` with the choices.
- [ ] Test first: `--zone` wins over a seat and records no seat.
- [ ] Parser, request and resolver tests; help, spec and skill updated.
- [ ] The typecheck check and the full suite pass.

E2E: day-03

## Comments

- 2026-11-27: opened from the CLI session review (ergonomics analysis).
- 2026-11-27: the owner answered the open questions in a survey (see Owner decisions). Status set to `wontfix`.
