# Issue 09 discovery: the dead skeleton goes: a member always has a window

Pre-written against 4c3bf683 before the run; re-check every file:line in the Issue's worktree. Builds on Issues 01 and 08 and changes no behaviour. 01 (from Issue 01) rewrites windows-come-and-go W:97-103/W:165, `WorkspaceState+Membership.swift` (`forgetWindow` doc :114), the codec and Invariants; 08 (from Issue 08) replaces `SettingsWindowModel.swift:723` `missing: members.count { $0.window == nil }` and the windowless member at `SettingsWindowModelTests.swift:582`. All line numbers below are main before 01: re-find each by its code. First step of the run: `grep -rnE '\.window == nil|window: nil' Sources Tests`. If a trace is left, stop and report it in discovery (08's fix, not a deletion here).

## Files that change

- Delete `Sources/KokoCore/Workspace/ClosedAppPolicy.swift`.
- `Sources/KokoCore/Workspace/Workspace.swift`: drop `closedAppPolicy` (:22), its `CodingKeys` case (:28), init parameter (:42) and assignment (:51). Add `encode(to:)` writing every `CodingKeys` case (`id, number, name, members, variants, activeVariant, lastFocused`), `encodeIfPresent` for `number` and `lastFocused`, plus the constant `"closedAppPolicy": "showMissing"` from a separate one-case key enum (a `CodingKeys` case with no stored property breaks the synthesized `init(from:)`). Short comment: older builds require the key; a later release removes it. `arrangements` (:31-34) is computed and stays unwritten. No `init(from:)` is written: synthesis skips the unknown key.
- `Sources/KokoCore/Workspace/Member.swift:1-16`: `window: WindowKey`, delete `fingerprint`, its init parameter and assignment, and the `:6` and `:8` comments.
- `WorkspaceState+Invariants.swift:39-42`: the `guard let key = member.window else { report(... "has no window") }` becomes `let key = member.window`. The untracked report (:44-46), rule and `Invariant.swift:10` doc stay. `:70` `member.window.map { shownOn[$0] = display }` becomes `shownOn[member.window] = display`.
- Unwrap sites (compiler finds them; all verified on main): `Delete.swift:63` (`compactMap(\.window)` -> `map(\.window)`), `:65`; `Variants.swift:51` (`flatMap` -> direct), `:75`, `:91`; `AppRules.swift:33`; `DisplayChange.swift:171`; `Send.swift:184,198`; `Accordion.swift:29`; `Cycle.swift:20`; `Activated.swift:105`; `Switch.swift:183`, `:244`, `:249`; `Seats.swift:187`; `Membership.swift:27` (`Member(id:app:window:)`), `:66`; `Debug/DebugWindowList.swift:37`; `ReadModel/ReadModel.swift:371`; `Command/CommandResolver.swift:471` (keep `state.windows[$0.window] != nil`), `:713` (drop `&& $0.window != nil`); `BarSnapshot/BarSnapshot.swift:136` (drop the filter). Keep each `windows[key]` lookup and other conditions.
- Stay as they are (dictionary lookup keeps them optional): `Cycle.swift:14`, `BuildMode.swift:111`, `Drag/WorkspaceState+Pointer.swift:184`, `Command/SavedArrangementDetail.swift:218` (that one is `current?.window`, `:219` `window.flatMap` is on a `TrackedWindow?`). `$0.window == key` comparisons compile either way.
- Comments: `Fingerprint.swift:1-2` per GLOSSARY.md:239-240; `Accordion.swift:24` drop "A missing app takes no place."; `Membership.swift:114` drop the `ClosedAppPolicy` sentence if 01 left it; `LiveWindowSystem.swift:50-52` (see Notes; windows-come-and-go quit section and bundle-id Open point, from Issue 01). Leave `RuntimeStateCodec.swift:14`, `PanelPlacement.swift:5`.
- Docs: `docs/spec/windows-come-and-go.md` W:173 (and any W:97-103 / W:165 line left citing `ClosedAppPolicy.swift`, a stored policy or a "missing app"); `docs/spec/README.md:54` clause; `docs/spec/build-mode-and-templates.md:223` pointer to ADR-0015 (`:270` quotes UX-11's closed-app setting in the Evidence list: reword like :223 or leave if it only quotes); `docs/spec/persistence-and-recovery.md:11` ("…`activeVariant`… closed-app policy, most recently focused member" -> the constant, ignored on read, ADR-0015). Not here: `zones-drag-and-snap.md:65` (03), `bar-bridge.md:186` (08), `menu-bar-and-login.md:114` (08), W:171-172 (04), GLOSSARY, ADR-0004/0009 pointers.
- Tests that stop compiling (construction loses `fingerprint:`): `ReadModelTests.swift:26-28`, `FirstLaunchTests.swift:171-174`, `DisplayAssignmentTests.swift:47`, `ObservedTests.swift:65`, `InvariantTests.swift:17,165,201,212`, `SettingsWindowModelTests.swift:580-584`, `RuntimeStateCodecTests.swift:39-40,55-57` and `:51` (`closedAppPolicy: .forget` goes). Unwrap helpers: `RandomSequenceTests.swift:891`, `OwnerDisplayChangeTests.swift:62`, `MembersOnEveryDisplayTests.swift:103`, `CrossingDisplaysTests.swift:111`, and (not in the Issue) `RandomSequenceTests.swift:546,766` (`guard let key = member.window`) and `Tests/KokoPlatformTests/EngineRequestTests.swift:1613` (`member.window.flatMap { ... }`), `RandomSequenceTests.swift:541`, `DisplayChangeKeepsWorkspacesTests.swift:111`, `DisplayAssignmentTests.swift:75`, `DebugWindowListTests.swift:28,31`, `CommandResolverTests.swift:1983`, `Support/RandomEvents.swift:623`; also construction sites `CommandResolverTests.swift:2361-2364`.

## Plan

1. Codec tests first in `RuntimeStateCodecTests` (copy `an unknown extra field is ignored` :243 and `a missing optional field decodes to its default` :253 for the object/data helpers :75-81, and the `state` fixture :11): (a) old-shape file (`closedAppPolicy: "forget"` on every workspace, `fingerprint: null` on every member, no `waitingPlaces`) decodes with the workspaces, members and arrangements and no places (passes on main, pins compatibility); (b) encoding writes `"closedAppPolicy": "showMissing"` on every workspace, no `fingerprint` key on any member, and no `number`/`lastFocused` key for a workspace without them (fails on main). Update :156 to "showMissing" with step 3. Commit.
2. `Member`, then everything the compiler rejects, in one pass: `swift build --build-tests`, fix each error by the list above only. Check `Member(` in `Tests/KokoPlatformTests` too.
3. Delete `ClosedAppPolicy`, write `Workspace.encode(to:)`, change :156 and `:51`. Run `scripts/test-file.sh Tests/KokoCoreTests/RuntimeStateCodecTests.swift`, then InvariantTests, ObservedTests, SettingsWindowModelTests. Commit.
4. The greps from the Issue's criteria (`compactMap\(\\.window\)|\.window\.(map|flatMap)|\.window (!=|==) nil` in Sources/KokoCore; `missing app\|ClosedAppPolicy` in Sources); comments; docs. Commit.
5. `swift build --build-tests && scripts/lint.sh`, then the full suite once at the end.

## Prior-art tests

`RuntimeStateCodecTests.swift:243-261` (extra/missing key edits on the encoded object), `:140-157` (`root["workspaces"]` assertions), `:296-330` (old-version file builders). `InvariantTests.swift:208-217` is the untracked-window test and must keep passing unchanged; no test covers the removed "has no window" report.

## Risks

- `Tests/KokoPlatformTests/EngineRequestTests.swift:1613` unwraps `member.window`; the Issue lists it in Files and Notes. Change only that line's unwrap.
- `RuntimeStateCodecTests.swift:55-57` builds a member with a non-nil fingerprint; dropping it must not change what the round-trip test asserts.
- `GatherTests.swift:474` `$0.window != nil` compiles with a warning and is always true; `lint.sh` may flag it. If so, drop the clause (no assertion changes).
- A hand-written `encode(to:)` that forgets a key fails the round-trip test (:83) but not an older build until it reads the file; check the key list against `CodingKeys` and the old-build requirement in the spec's Codec section.
- Issues 01 and 03-08 may add code reading `member.window` optionally (a fill or place helper): the compiler finds `guard let`/`.map`, grep finds `compactMap`/`!= nil`.

## Defaults taken

- Sites that compile with a warning are fixed anyway (the Issue's grep criterion requires it).
- `LiveWindowSystem.swift:50-52` new wording: an app without a bundle id shares the empty one with every other such app; its windows leave no waiting place and never fill one.
- The six fixtures with `closedAppPolicy: .forget`/`fingerprint:` lose only the argument; the old-shape test sets the legacy values in JSON, not in Swift.
