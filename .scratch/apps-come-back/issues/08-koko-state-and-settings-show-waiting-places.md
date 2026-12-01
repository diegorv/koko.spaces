# 08: `koko state` and the Settings window show waiting places

**What to build:** The only two places where a waiting place can be seen (spec, Decisions, "Visibility"; Behaviour, "What the owner sees", its `koko state` and Settings window bullets). `koko state` lists each workspace's waiting places, and the Workspaces page shows "N waiting" per app in place of the "missing" count, which is always 0. It reads 01's `WorkspaceState.waitingPlaces` and nothing else of the feature, so it runs alongside 02. It shares `docs/spec/cli.md` with 07, so those two run one after the other. A provisional place shows in neither.

**`koko state`** (`Sources/KokoCore/ReadModel/ReadModel.swift`):
- `ReadModel.Workspace` (`:227-259`) gains `waiting`, always an array: one entry per waiting place whose owner is the workspace, in member-id order. Each entry has exactly `app` (the name macOS shows, through the existing `appName` argument, `:343`, else `null`), `bundleId` and `title` (the place's last non-empty title, else `null`). The entry is a new struct with a hand-written `encode(to:)` that writes every key, nil as `null`, as `Window` does (`:67-132`). Provisional places are left out.
- `currentSchemaVersion` becomes 11 (`:307`).
- `revisionKey(of:)` (`:420-427`) clears each place's title as it clears window titles, so a title never moves the revision. Its doc comment (`:414-419`) says so.
- `changedParts(since:)` (`:438-455`) adds `workspace:id:<id>.waiting` when a workspace's `waiting` differs, next to `.windows`, `.zones` and `.variants`. Its doc comment (`:429-437`) lists it.
- With no live inputs (`source: "file"`, `Sources/KokoCore/ReadModel/KokoCommand.swift:185`), `waiting` lists the places decoded from state.json as they are. Their validity is transient (01), so it is not on disk and nothing filters them: a place past its 10 min can be listed.

**Settings window, Workspaces page:**
- `SettingsWindowModel.WindowsItem` (`Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift:108-128`): `missing` and `missingTitle` go. It gains `waiting`, the number of the app's waiting places in the workspace, and `waitingTitle`, "1 waiting", "2 waiting", nil at 0. `count` is the number of the app's members. `countTitle` is nil at 0, so a row with only places shows "N waiting" alone.
- The rows (`:720-724`) group the workspace's members and its waiting places by app: one row per app that has either, sorted by name, then bundle id, as now. A workspace with only places has rows, so "No windows" (`noWindowsNote`, `:430`; shown while `item.windows.isEmpty`, `Sources/KokoSpaces/WorkspacesPageView.swift:174-177`) does not show.
- `WorkspacesPageView.swift:178-189`: the row shows `waitingTitle` where `missingTitle` was (`:183-186`), and `countTitle` only when it is not nil.
- `Sources/KokoSpaces/SettingsWindowView.swift:31-34`: `appNames` adds the apps of `engine.state.waitingPlaces`, so a row with only places shows the app's name, not its bundle id.

**e2e harness** (the spec does not list it): the oracle reads schema 10 strictly (`e2e/src/oracles/state.ts:1`, `:57`, `:167`, `:181-182`), so every live run would fail with `ContractDrift` once koko prints 11. It moves to 11, and `KWorkspace` (`:46-55`) and its reader (`:157-165`) gain `waiting: { app: string | null; bundleId: string; title: string | null }[]`. Everything that writes a schema-10 state moves with it: `e2e/src/oracles/state.test.ts:28`, the Swift copies in `e2e/src/fixtures/koko-state.ts` (`:66`, `:233`, `:474` and the others), the seven `e2e/src/scenarios-test/testdata/state-*.json` (`:46` each), `e2e/src/safety/fake-desk.ts:19,44`, the workspace that `e2e/src/scenarios-test/fakes.ts:467` creates, the `KWorkspace` literals pushed in `e2e/src/scenarios-test/scenario-list.test.ts:516`, `fixtures.test.ts:94` and `:238` and `presets.test.ts:291` (each gains `waiting: []`; `bun run typecheck` finds any other), and build01.c2 (`e2e/scenarios/build/build-01-koko-starts-with-nothing.scenario.ts:167,175,176`), which checks `schemaVersion !== 10`.

**Docs:**
- `docs/spec/koko-state.md`: `:13` says `11`, and that version 10 had no `waiting` on workspaces. `:23` lists `waiting` among a workspace's keys. `:25` describes a `waiting` entry (`app`, `bundleId`, `title`, member-id order, waiting places only, not provisional ones) and says that from the file it may list places past their validity. The Fixed values row (`:81`) goes from `9` to `11`. The Evidence line (`:29`) names the new tests.
- `docs/spec/menu-bar-and-login.md:114`: '"1 missing" in orange for windows whose app closed' becomes "N waiting" for the app's waiting places, and a workspace with only places lists them instead of reading "No windows". Its Evidence (`:116`) names the renamed test.
- `docs/spec/bar-bridge.md:186`: the "Not covered" bullet says the bar lists apps with windows only, and waiting places are never listed (ADR-0015, apps-come-back spec "Places elsewhere in koko").
- `docs/spec/cli.md:828`: the `conflict.changed` labels gain `.waiting`.
- `GLOSSARY.md:296`: **Read model** lists the workspace's waiting places.
- `docs/manual-checks.md`: §22 (`:722-755`) gains the step under Manual checks below, this Issue under its "Points here", and a Record line for it. Rule 7 (`:31`) says `koko state` (schema 8 today, stale already) and becomes schema 11.

**Files:** Sources/KokoCore/ReadModel/ReadModel.swift,Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift,Sources/KokoSpaces/WorkspacesPageView.swift,Sources/KokoSpaces/SettingsWindowView.swift,Tests/KokoCoreTests/ReadModelTests.swift,Tests/KokoCoreTests/SettingsWindowModelTests.swift,docs/spec/koko-state.md,docs/spec/menu-bar-and-login.md,docs/spec/bar-bridge.md,docs/spec/cli.md,GLOSSARY.md,docs/manual-checks.md,e2e/src/,e2e/scenarios/build/build-01-koko-starts-with-nothing.scenario.ts

**Blocked by:** 01

**Status:** ready-for-agent

**Notes:**

- Use the names 01 gave the record and its fields (owner workspace, member id, bundle id, last title, provisional flag). Read them from `WaitingPlace.swift` on main. Invariant 13 makes every place name an existing workspace, so every place lands in exactly one workspace's `waiting`.
- **The e2e fixtures are copies.** `e2e/src/fixtures/fixtures.test.ts:20` checks that each fixture marked `literal` is still written in its Swift test. Update the exact-JSON literals in `ReadModelTests` first (`"schemaVersion" : 10` at `:160`, `:400`, `:561`, `:735`; `"waiting" : []` on every workspace, sorted keys put it last), then copy them into `koko-state.ts` as they are. Do not write the e2e JSON by hand.
- **The Settings fixture holds a missing member.** `SettingsWindowModelTests.homeDesk()` (`:564-589`) gives workspace 2 a GitHub Desktop member with `window: nil` (`:582`), the only source of today's "1 missing" (`:676-688`). Replace that member with a waiting place of workspace 2, and update the fixture's doc comment (`:564-567`). Leave `Member.window` and `Member.fingerprint` as they are: 09 removes them. Only the test at `:676` reads workspace 2's members; the other users of `homeDesk()` (`:610`, `:637`, `:665`, `:764`) assert no window count, so dropping member 2 breaks none of them. Workspace 2's GitHub Desktop count becomes 1.
- **Provisional places stay out of the Settings count too.** This follows the spec's assumed read model shape. A provisional place belongs to a window closed while its app runs, and lives at most 30 s (02). Showing "1 waiting" for a window closed on purpose would be wrong.
- `cli.md` and `GLOSSARY.md` are not in the spec's doc list, but both name what `koko state` holds and would go stale. `cli.md` is also in 07's Files, so 07 and 08 no longer run at the same time.
- The status menu and the bar stay as they are: a workspace with only places still reads `empty` (`StatusMenuModel.swift:279-280`), and the bar lists apps with windows only (`BarSnapshot.swift:136`). No test there changes.
- No `E2E:` line: nothing moves on the desk. build01.c2 reads the schema, and the next live run checks the harness change.
- Must NOT include: `Member.window` changes (09), the HUD, any fill.

- [ ] Test first (ReadModelTests): a workspace with two waiting places and one provisional place lists two `waiting` entries in member-id order, each with `app`, `bundleId` and `title`, and `app` is `null` when `appName` gives none. A workspace with no place has `"waiting" : []`. `schemaVersion` is 11.
- [ ] Test first: a place that appears or goes adds `workspace:id:<id>.waiting` to `changedParts` and changes the revision key. A change to a place's title alone changes neither.
- [ ] Test first: a read model with no live inputs (`source: "file"`) lists the places as they are, one past its validity included.
- [ ] The exact-JSON tests in ReadModelTests write schema 11 and `waiting`, and the e2e fixtures copied from them match them.
- [ ] Test first (SettingsWindowModelTests): an app with one window and two waiting places in a workspace shows one row with "1 window" and "2 waiting". An app with only places shows "N waiting" alone, under its app name. A provisional place adds nothing. A workspace with only places has rows, so it does not read "No windows". No row says "missing".
- [ ] The e2e oracle reads schema 11 and `waiting`, and an oracle test shows that a workspace without `waiting` is a `ContractDrift`. Every fixture, testdata file and fake reads schema 11 with `waiting`, build01.c2 checks 11, and `cd e2e && bun test && bun run typecheck` passes.
- [ ] Docs updated: `koko-state.md` (`:13`, `:23`, `:25`, `:81`, the file case, the Evidence), `menu-bar-and-login.md:114`, `bar-bridge.md:186`, `cli.md:828`, the glossary's **Read model**, and `manual-checks.md` §22 and rule 7.
- [ ] The typecheck check and the full suite pass.

## Manual checks

- `docs/manual-checks.md` §22, the new step: open TextEdit with a new document (an app the check launched, per rule 1), send its window to the hidden workspace with `koko send id:<id> --window <key>`, then quit TextEdit with ⌘Q. Within 10 min the hidden workspace's detail on the Workspaces page shows a TextEdit row that reads "1 waiting" and no window count, and `koko state` lists `{"app": "TextEdit", "bundleId": "com.apple.TextEdit", "title": …}` in that workspace's `waiting`. After 10 min and any window event, the row and the entry are gone.
- If the step shows nothing while only 01 is merged, TextEdit's window probably went before its pid in an earlier poll, the case 02's provisional place catches (P3). Run the step again once 02 is merged.

## Comments
