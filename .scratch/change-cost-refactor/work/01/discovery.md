# 01 discovery: one decode helper and one encode helper for the dry-run and if-revision pair

Lines at eb97bf0a (spec baseline d89ec751; no Source file of this ticket changed in between).

## Disagrees with the spec

- The spec says the `arrangement` request has no literal wire test. It has one: `Tests/KokoCoreTests/CommandRequestTests.swift:360-385`, added in d44de2e4. It has literal sorted-key lines for `.arrangement(.save)`, `.apply` and `.remove` (:367-378), plus `arrangementShow` and `arrangements`, each also round-tripped through `decode(line:)` (:383-384). So the "write the arrangement test first" step is not needed; step 1 below replaces it.
- Spec says 25 decode and 25 encode sites. Confirmed, but 2 of the 25 decode sites and 2 of the 25 encode sites each serve several commands (see below), so 23 are inline.

## Files that change

- `Sources/KokoCore/Command/CommandRequest.swift` only (599 lines). Test file: `Tests/KokoCoreTests/CommandRequestTests.swift`.
- Request cases that carry the pair (25): `:12, :15, :18, :22, :26, :29, :32, :34, :37, :41, :43, :46, :53, :57, :60, :67, :69, :72, :74, :77, :80, :84, :86, :95 (profile), :103 (arrangement)`. Cases with neither flag (8): ping, state, templates, rules, profiles, displayRules, arrangements, arrangementShow (`:6-8, :49, :63, :89, :92, :98, :101`). No case has only one of the two.
- Decode, in `init(from:)`: 23 inline sites at `:184-185, :190-191, :196-197, :202-203, :209-210, :214-215, :219-220, :225-226, :231-232, :238-239, :243-244, :249-250, :256-257, :263-264, :270-271, :278-279, :283-284, :289-290, :295-296, :302-303, :308-309, :316-317, :323-324`, plus the two helpers at `:375-376` (arrangement, serves 3 commands) and `:384-385` (profile, serves 7). Total 25.
- Encode, in `encode(to:)`: 23 inline sites, each two lines, at `:397-398, :403-404, :409-410, :415-416, :423-424, :428-429, :433-434, :439-440, :445-446, :452-453, :457-458, :463-464, :470-471, :478-479, :485-486, :494-495, :499-500, :505-506, :511-512, :518-519, :524-525, :532-533, :539-540`, plus `:577-578` (profile, after its inner switch) and `:594-595` (arrangement, after its inner switch). Total 25.
- Variations: none in the pair. Every decode is `container.decode(Bool.self, forKey: .isDryRun)` (required, no default) then `decodeIfPresent(String.self, forKey: .ifRevision)`. Every encode is `encode(isDryRun, forKey: .isDryRun)` (always written, also when false) then `encodeIfPresent(ifRevision, forKey: .ifRevision)`. Keys: `.isDryRun` maps to the string "dryRun" (`:143`), `.ifRevision` to "ifRevision" (`:140`). The decode sites differ only in the fields before the pair (some with `?? false`, e.g. `:208, :242, :262, :277`; the encode sites write those as "only when true" `:422, :456, :477, :493`), which stay as they are.
- Existing helpers: `private static func arrangement(_:in:)` (`:371-377`) and `profile(_:in:)` (`:380-386`) take the action or change and the `KeyedDecodingContainer<CodingKeys>` and return `Self`; each decodes the pair. There is no encode helper. Add one decode helper that returns the pair and one encode helper that writes it, next to these, then call them from the 23 inline sites and from the two helpers.
- Wire order: `CommandProtocol.encode` sets `.sortedKeys` (`CommandProtocol.swift:11-13`), so the order of the encode calls never reaches the wire. The reply type has no repetition: its mutation reads and writes `dryRun` once (`CommandReply.swift:525, :605`). Out of scope.

## Plan (tests first, each seen failing)

1. Seen-failing check of the existing arrangement test: change one key in `CommandRequest.encode` (`:594`, write `isDryRun` under `.off`), run the arrangement test, see it fail, revert. No new arrangement test.
2. Add one test, `a request line without dryRun does not decode`, as `@Test(arguments:)` (SW-20) with one literal line per request case without `"dryRun"` (25 lines: 23 commands, `profile-add`, `arrangement-save`), each expecting `.invalid`. Today nothing pins that `dryRun` is required: the only invalid-line cases at `:278-306` miss a workspace. Seen failing by changing one site to `decodeIfPresent ?? false`; revert. Commit as `test:` before the source change.
3. Add the helpers; replace the 23 inline decode sites, the 23 inline encode sites, and the pair inside the two helpers, one `refactor:` commit. Run `CommandRequestTests`, `CommandParserTests`, `KokoCommandTests`, `LiveCommandSocketTests`, `EngineRequestTests`. Every existing test stays unchanged.
4. Re-run `scripts/health.sh` duplicate lines for the request (baseline 164 of 599).

## Defaults taken (open questions)

- Decode helper returns a small tuple `(isDryRun: Bool, ifRevision: String?)` from the container; encode helper takes the two values and `inout` container. Both are `private static` in the same extension (they use the private `CodingKeys`), no new type (SW-30).
- The two existing helpers keep their names and call the new decode helper.
- No test of "ifRevision: null": `decodeIfPresent` and `encodeIfPresent` behavior is unchanged.

## Risks

- The one real way to change the wire is to make `isDryRun` optional or default in the helper; step 2 guards the decode side. The encode side is pinned by a literal line per case at `CommandRequestTests.swift:20-385`. Seven plain cases (switch, focus-display, zone, delete, new, rule-set, seat), the profile family and the arrangement family have a literal line both with and without `ifRevision`; the rest have one of the two. This is enough, since all 25 sites then go through the same helper.
- Pending Issues: none edits `CommandRequest.swift`, `CommandParser.swift` or `CommandProtocol.swift`. Checked the ready-for-agent Issues of `bug-audit-*`, `log-architecture-2026-12-03` 01-04 and `logging-audit-2026-12-02` 18 by grep; logging-audit 11 is resolved and 30 is needs-triage. `bug-audit-2026-11-30` Issue 05 names `CommandResolver.swift` (not these files). `bug-audit-2026-12-01` Issue 08 carries "expected profile and combination through the replacement request" for Settings; if it widens `ArrangementAction` (`ArrangementAction.swift`), the `arrangement` coding at `:103, :371, :583` could change, so re-read it before building. That Issue does not name the CLI request.
- The parser repeats the same pair in about 25 request constructions (`CommandParser.swift`, e.g. `:114-115`); Issue 02 leaves them as they are (its decisions).
