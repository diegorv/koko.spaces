# 01: Seats change only when asked

**Status:** ready-for-agent

**Blocked by:** none

**What to build:** See `../spec.md`, owner decisions 2026-11-25 (1, 2), and the answer of the same day that build mode still seats. Today every snap records a seat for the whole app (`snap(recordsSeat: true)`, `WorkspaceState+Zone.swift:66-77`), and a free drop, a send, a crossing or a gather rewrites or drops seats, `koko seat`'s included (`reseat`, called from `Pointer.swift:111`, `Membership.swift:51`, `:82`). From now on:

- Outside build mode a snap (a drop on a zone, ⌃⌥⌘F1–F9, `koko zone`) only places the window; no seat changes.
- In build mode (the seat editor) a snap on the build display seats the app, as today, and a ⇧-drop or a free drop there removes the app's seat in the workspace being built; the panel says so.
- A send, a crossing, a ⌘Tab bring-in or a gather never changes a seat, in either workspace.
- `koko zone <n> --window <key> --seat` places and seats in one command (outside build mode too).
- `koko seat`, `koko unseat`, build-mode snaps and `settings.json` are the only writers of seats.

Multi-display: a crossing is a two-display case; core tests on fixture A. Not hand-checked on two monitors.

- [ ] Core: `snap` seats only while building on the build display (or when the event asks for it, for `--seat`); `reseat` is no longer called by a send, a crossing, a bring-in or a gather; a free drop or ⇧-drop calls it only while building on the build display. Tests in `SeatsTests`: a snap outside build mode leaves `seats` unchanged; one in build mode seats; a free drop outside build mode keeps a `koko seat` seat; a send and a crossing keep the seats of both workspaces. Existing tests that expected the old recording change because the decision changed: list them in Comments.
- [ ] `koko zone` gains `--seat`: `CommandRequest.zone` carries it, the resolver sends the snap with seating, and the reply's `acted.variant` names the variant seated (CommandParserTests, EngineRequestTests). Without `--seat` the reply's `messages` say nothing about seats.
- [ ] Build panel (the build-mode HUD/panel text): one line saying "Snapping a window here seats its app; ⇧-drop removes the seat."
- [ ] `RandomSequenceTests`: the `seatedJoins`/`gathers` counters still fire (seats now come only from build-mode snaps and seat events in the random draws; tune their own generators without shifting seeds if a counter drops to 0, and say so in Comments).
- [ ] Docs: `docs/spec/build-mode-and-templates.md` (Seats: Recording, Removing, the "To remove a seat" paragraph), `docs/spec/send-and-hotkeys.md` (F-keys place only), `docs/spec/cli.md` (`koko zone`, `--seat`), help, `skills/koko/SKILL.md` (the rules saying `zone` records a seat and that a drop or send moves it).
- [ ] `swift test`, `cd e2e && bun test && bun run typecheck` pass.
