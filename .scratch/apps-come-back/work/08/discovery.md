# Issue 08 discovery: `koko state` and the Settings window show waiting places

Pre-written against 4c3bf683 before the run; re-checked against 96b039ce (01 merged): every file:line below holds. Builds on `work/01`: `WorkspaceState.waitingPlaces` and `WaitingPlace` (from Issue 01, `Sources/KokoCore/Workspace/WaitingPlace.swift`: member id, bundle id, owner workspace, last non-empty title, provisional flag; the clock is a transient field on `WorkspaceState`, out of `CodingKeys`). Read the exact field names there; this file uses the spec's. Nothing of 03-07 is needed. Lines below are today's, before 01 moves any of them.

## Files that change

- `Sources/KokoCore/ReadModel/ReadModel.swift`
  - New `ReadModel.Waiting` struct (`app: String?`, `bundleId: String`, `title: String?`), `Encodable, Equatable, Sendable`, hand-written `encode(to:)` writing every key, nil as `null`, like `Window` (:67-132).
  - `Workspace` (:227-259): `waiting: [Waiting]`, in `CodingKeys` (:243) and `encode` (:247-258), after `variants`.
  - `init` (:367-410): in `state.workspaces.map`, `waiting` = `state.waitingPlaces` with owner == workspace id and not provisional, sorted by member id, `app: appName(place.bundleID)`; passed to `Workspace(...)` (:407-409).
  - `currentSchemaVersion` 10 -> 11 (:307).
  - `revisionKey(of:)` (:420-427): also clear each place's title; its doc (:414-419) says so. Today it only loops `state.windows.keys`.
  - `changedParts(since:)` (:438-455): `if workspace.waiting != old.waiting { parts.append("\(label).waiting") }` after `.variants`; doc (:429-437) lists `.waiting`.
- `Sources/KokoCore/ReadModel/KokoCommand.swift:185`: the file case, `ReadModel(state:appName:)` with no `live`; no change expected, the init lists places as decoded (no clock is read).
- `Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift`
  - `WindowsItem` (:108-128): drop `missing`, `missingTitle`; add `waiting: Int`, `waitingTitle` ("1 waiting", "2 waiting", nil at 0); `countTitle` (:125) nil at 0; update the init (:117) and the doc comments.
  - `workspaceItems` rows (:720-724): group `workspace.members.values` and the workspace's non-provisional places by app (union of keys), `count` = members, `waiting` = places; sorted by (name, bundle id) as now (:728). `$0.window == nil` (:723) goes with `missing`.
  - `noWindowsNote` (:430) unchanged; it shows while `item.windows.isEmpty`, so a places-only workspace now has rows.
- `Sources/KokoSpaces/WorkspacesPageView.swift:178-189`: `windows.waitingTitle` in orange where `missingTitle` was (:183-186); `countTitle` only if non-nil.
- `Sources/KokoSpaces/SettingsWindowView.swift:30-35`: `appNames` set adds `engine.state.waitingPlaces.map(\.bundleID)` next to the members' apps (:33).
- e2e: `e2e/src/oracles/state.ts` comment :1, `KokoState.schemaVersion` :57, reader `oneOf(10)` :167, guard and message :181-182 -> 11; `KWorkspace` (:46-55) gains `waiting: KWaiting[]`; new `KWaiting`; reader `workspace` (:157-165) gains `waiting: arr(obj({ app: nullable(str), bundleId: str, title: nullable(str) }))`.
  - Schema 10 writers: `e2e/src/oracles/state.test.ts:28`; `e2e/src/fixtures/koko-state.ts:66`, `:233`, `:474` (Swift copies, `literal`, checked by `fixtures.test.ts:20`); `e2e/src/scenarios-test/testdata/state-*.json:46` (after-call, after-notes, coding, fresh, midday, morning, owner-split); `e2e/src/safety/fake-desk.ts:44` and its `ws` helper (:19, builds `KWorkspace`); `e2e/src/scenarios-test/fakes.ts:467` (new `KWorkspace` literal); `KWorkspace` literals pushed in `e2e/src/scenarios-test/scenario-list.test.ts:516`, `fixtures.test.ts:94,238`, `presets.test.ts:291` (add `waiting: []`); `e2e/scenarios/build/build-01-koko-starts-with-nothing.scenario.ts:167,175,176`. `bun run typecheck` finds every other `KWorkspace` literal.
- Docs: `docs/spec/koko-state.md` :13, :23, :25, :29, :81; `docs/spec/menu-bar-and-login.md:114` (one paragraph; the "1 missing" clause is inside it) and Evidence :116; `docs/spec/bar-bridge.md:186`; `docs/spec/cli.md:828`; `GLOSSARY.md` **Read model** (heading :295, text :296); `docs/manual-checks.md` rule 7 :31 ("schema 8" today), §22 :722-755 (steps 1-9; add step 10, Points here, a Record line).

## Plan

1. Tests first, `ReadModelTests` (`Tests/KokoCoreTests/ReadModelTests.swift`): exact-JSON tests at :160, :400, :561, :735 take `"schemaVersion" : 11` and `"waiting" : []` (sorted keys put it between `variants` and `windows`, not last as the Issue says); add the two-places-plus-one-provisional test (`app: null` for a bundle `appName` (:9) does not know), the `changedParts` and revision-key tests, the file-source test. Run: fail. Then `ReadModel`. Commit.
2. Tests first, `SettingsWindowModelTests`: rewrite :676-688 and `homeDesk()` (:564-589; member 2 with `window: nil` becomes a waiting place of workspace 2; fix the doc :564-567), add the places-only and provisional cases. Then the model and the two views. Commit.
3. e2e: oracle test first (a workspace without `waiting` is a `ContractDrift`), then the oracle; copy the Swift JSON of step 1 into `koko-state.ts` as it is; testdata, fake-desk, fakes, build01.c2. `cd e2e && bun test && bun run typecheck`. Commit.
4. Docs, glossary, manual check. Commit.

## Prior-art tests

- `ReadModelTests.swift`: `state` fixture (:37-), `appName` (:9), `tracked`/`member` helpers (:13, :23), key test :369-383, `park frames...` :1111, `changed parts` :1149-1172 (the `retitled` case is the model for a title-only change), file source :676, `ReadModel(state:appName:live:)` with a `live` value at :948.
- `SettingsWindowModelTests.swift`: `homeDesk()` :564, `deskModel(_:rules:)` :593, `workspace(id:number:name:)` :1013, windows-by-app test :676.
- `e2e/src/oracles/state.test.ts:28` and its drift tests; `fixtures.test.ts:20`.

## Risks

- `homeDesk()` has other users than :676 (:610, :637, :665, :764). None asserts a window count, so removing member 2 (workspace 2's GitHub Desktop count goes to 1) breaks none of them; re-run the whole file anyway.
- `WindowsItem.init` has callers in tests only through :682-683; any `missing:` argument elsewhere is a compile error, which is the check.
- With 01's clock transient, nothing in `ReadModel` can filter expired places; do not add a time input to `ReadModel.init`.
- The e2e Swift copies must be copied from the updated Swift literals, not typed; `fixtures.test.ts` fails on drift.
- 07 also edits `docs/spec/cli.md`; take the newer file when both are merged.

## Defaults taken

- `waiting` sorts by member id; `app` is `appName(bundleId)`, so a bundle the machine does not know is `null`.
- The Settings row's `waiting` count and the `koko state` list both exclude provisional places.
- A workspace with only places keeps `empty` in the status menu and no bar entry (`StatusMenuModel.swift:279-280` counts members only); no test there changes.
- The oracle's `KWaiting.title` is `string | null`; no scenario gets an `E2E:` line.
