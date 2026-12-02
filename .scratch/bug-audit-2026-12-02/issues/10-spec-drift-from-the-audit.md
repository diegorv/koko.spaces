# 10: Spec, skill and comment lines match the code again

**What to build:** Rewrite or remove the documentation lines below that no longer match the code. Documentation only: no behaviour changes.

**Blocked by:** None (can start immediately).

Status: needs-triage
Source: bug audit 2026-12-02 (several areas; a second reading confirmed each line against the code)

## The lines

- [ ] `docs/spec/switching-and-show-all.md:42` says new workspace, build mode and the name prompt still act on the main display. They act on the focused display (`WorkspaceState+Switch.swift:187`, `WorkspaceState+BuildMode.swift:51`); the same line's ⌃⌥⌘N sentence and `workspaces.md:11` already say so.
- [ ] `docs/spec/windows-come-and-go.md:135` says a comeback ends build mode. It ends build mode only when it switches the build display (`WorkspaceState+Observed.swift:563` → `endModes`, `WorkspaceState+Switch.swift:136-141`), as `switching-and-show-all.md:130` says.
- [ ] `docs/spec/displays.md:3`, `:85`, `:141`, `:293`, `:339` and `:346` say send, delete, cycle and zones act on the main display, or wait on Issues 13 and 14. They use the focused display (`WorkspaceState+Send.swift:39`, `WorkspaceState+Cycle.swift:12`, `WorkspaceState+Handle.swift:229`), and zones snap on the display under the cursor (`displays.md:129-133`). The same fix applies to `bar-bridge.md:195`, which says zones and parking use the main display's visible frame.
- [ ] `docs/spec/bar-bridge.md:197` says a pill without `display=` switches the focused display. Since ADR-0017 a hidden workspace opens on its own display, as `bar-bridge.md:103` and `switching-and-show-all.md:34` say.
- [ ] `docs/spec/bar-bridge.md:19` and `:194` say six top-level keys; the snapshot has seven (`BarSnapshot.swift:146-155`). ADR-0009 (`:18`) and the comments at `Sources/KokoCore/BarSnapshot/BarSnapshot.swift:5` and `Sources/KokoPlatform/BarSnapshot/LiveDeskChangeNotifier.swift:7` point at `.scratch/bar-bridge/spec.md` and the dotfiles' `.scratch/sketchybar-v2b/spec.md`, both now under `.scratch/archived/`; point them at `docs/spec/bar-bridge.md` as the one contract.
- [ ] `docs/spec/cli.md:62` says `koko ping`'s `app` is `"<short version> (<build>)"`; an installed bundle sends `"<short version>-<commit>"` (`Sources/KokoCore/SettingsWindow/AppVersion.swift:34-39`, `scripts/bundle.sh:44`). Fix the sentence and the JSON examples (`:59`, `:137`, and the others).
- [ ] `skills/koko/SKILL.md:100` and the `help protocol` text (`KokoCommandHelp.swift:681-682`) name only `state`, `ping`, `templates` and `rules` as reads that print JSON. `profile list`, `display-rule list` and `arrangement list|show` print JSON too and reject `--json` (`CommandParser.swift:582-585`, `:619-634`, `:673-675`), and `koko log` prints JSON only with `--json`.
- [ ] `docs/spec/persistence-and-recovery.md:283` (Fixed values) says this build writes schema 5 with four migration steps; it writes 6, with steps from 1 to 5 (`RuntimeStateCodec.swift:33-42`), as `:129` says.

The dotfiles side of the bar contract (`.scratch/archived/sketchybar-v2b/spec.md`, Contract) also lacks `focused` and `displays`; that copy lives in the dotfiles repo and is out of scope here.

## Comments

- 2026-12-02: Found by a static audit at `de420a07`. Line numbers are at that commit.
