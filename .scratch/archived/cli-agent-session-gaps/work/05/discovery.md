# Discovery: Issue 05, `koko state` gives workspace and zone numbers, whether a window is parked, and each workspace's preferred display

Read: the Issue, `spec.md`, `GLOSSARY.md` (Preferred display, Read model, Revision), `docs/swift.md`, ADR-0010, ADR-0011, ADR-0014, `docs/decisions/open-questions.md` and `ux-decisions.md` (nothing on the revision or the read model), and the work folder of Issue 04 for the pattern. No conflict: the criteria can all hold, so the build goes on.

## Files that change

- `Sources/KokoCore/ReadModel/ReadModel.swift`: schema 7 (`:239`); `Display.activeWorkspaceNumber` (`:21-49`, init `:279-283`); `Window.zoneNumber` and `Window.visibility`, a nested `Visibility` enum like `Trust` (`:52-98`, init `:288-304`); `Workspace.preferredDisplay` (`:193-219`, init `:322-324`); the type doc comment (`:3-9`). `revisionKey` (`:334-341`) needs no change: it is the model, so the new fields join the key, and `visibility` is a string, so park frames stay out.
- `Sources/KokoCore/ReadModel/KokoCommand.swift`: `run` (`:25-50`) gets `readSettingsFile: () throws -> Data? = { nil }`; `liveState` (`:55-68`) and `state` (`:149-170`) pass it on. `state` sets `state.preferredDisplays` from the decoded settings; a throw or a decode error gives `[:]`, so a missing or unreadable `settings.json` still succeeds with `null`.
- `Sources/KokoCLI/KokoCLI.swift:16-28`: `readSettingsFile` reads `LiveSettingsFile(bundleID:).url`.
- `Sources/KokoCore/ReadModel/KokoCommandHelp.swift:84-100`: the `state` page.
- Tests: `ReadModelTests` (four exact-JSON literals at `:153, :383, :533, :699`), `KokoCommandTests`, `EngineRequestTests` (`prefer --clear and rule-remove` `:2234-2265`), `SendTests` for the send into a hidden workspace.
- Docs: `docs/spec/koko-state.md`, `docs/spec/cli.md` (`:137`, `:642-646`, `:809`), `docs/adr/0014` (dated amendment), `GLOSSARY.md` (Preferred display, Read model, Revision), `skills/koko/SKILL.md` (`:19, :23-24, :29, :68, :110, :211`).
- e2e: `e2e/src/oracles/state.ts` (schema 7 type, `oneOf(7)`, `:142-143`, new keys), `state.test.ts` (`:28`, `:69`), `fixtures/koko-state.ts` (three copied literals, `:55, :211, :439`), `safety/fake-desk.ts` (`:27` and the `ws()` literal), `scenarios-test/testdata/state-*.json` (seven files; schema 6 at line 44).

## Plan (test first where there is a seam)

1. ReadModelTests: the activeWorkspaceNumber test (side display shows id 3 = number 2; overflow gives `null`); a zoneNumber test on a separate small state with zone id 5 at number 1 (not the shared fixture, so the four literals change only by the new keys); visibility for a hidden parked window, a shown one and a left-alone window in a hidden workspace; the revision-key equality test (park frame, parkedTopLeft, title, binding); the preferredDisplay model and key test.
2. SendTests: a send into a hidden workspace gives `visibility` `parked`.
3. EngineRequestTests: prefer moves the revision and a stale if-revision is refused; rule-set and rule-remove keep the revision; update `prefer --clear and rule-remove` to the new revision.
4. KokoCommandTests: file state takes `preferredDisplay` from settings; null when missing or unreadable.
5. Implement, regenerate the exact-JSON literals from the test output, copy the same literals into the e2e fixtures.
6. e2e: schema 7 in the oracle, fake desk and testdata.
7. Docs and skill at every line the Issue lists.

## Defaults taken

- Offline `preferredDisplay` comes from `settings.json` (owner decision). Missing or undecodable settings give `null`.
- `visibility` is the stored `TrackedWindow.visibility` as `"parked"` or `"shown"`; the spec and skill say the three exceptions (restore failure, left-alone, show all).
- `zoneNumber` is the index plus one of the zone with the placement's id in the current layout.
- `testdata/state-*.json` are derived, not captured: `activeWorkspaceNumber` and `zoneNumber` from the file's own lists, `visibility` as `parked` for a non-left-alone window on a hidden workspace, `preferredDisplay` `null` (settings are not in the file). Flagged in the report.

## Risks

- Engine tests that pin an exact revision after a `prefer` move by one (named in the Issue).
- `KokoCommandHelpTests` may cap the help length; the state page grows.
- The e2e literals must stay equal to the Swift text after whitespace removal (`fixtures.test.ts`).
- Every e2e testdata file is parsed by `parseState`, so a missing new key fails the scenario tests, not just the typecheck.
