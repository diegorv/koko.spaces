# Review: 01, the request's dry-run and if-revision helpers

**Verdict: ready after fixes.** The facts hold, the decisions hold, and the size is right. Criterion 2 names an edit that cannot fail the tests it names, and criterion 1 has no seen-failing step.

Read at the worktree HEAD (4b014d58, Sources same as eb97bf0a): `CommandRequest.swift`, `CommandProtocol.swift`, `CommandRequestTests.swift`, `CommandReply.swift:525, :605`, and every ready-for-agent Issue under `.scratch/`. Nothing was built or run.

## Verified

- 25 cases carry the pair (`CommandRequest.swift:12-103`, discovery list exact). The 8 reads carry neither. 23 inline decode pairs (:184-324) plus the two helpers (:375-376, :384-385). 23 inline encode pairs (:397-540) plus :577-578 and :594-595. Every decode is `decode(Bool)` then `decodeIfPresent(String)`, and every encode is `encode` then `encodeIfPresent`. There is no variation.
- Key order cannot reach the wire: `.sortedKeys` (`CommandProtocol.swift:13`), and requests are encoded only through `line()` (`LiveCommandSocketClient.swift:17`).
- Decode order cannot be observed either: the only decoder is `decode(line:)`, and it maps every throw to `.invalid` (:125, called from `LiveCommandSocketServer.swift:261`). A helper that decodes the pair before the other fields is safe.
- Each of the 25 cases, and each of the 10 profile and arrangement wire names, has a literal encode row that contains `"dryRun"` with both `true` and `false` values (`CommandRequestTests.swift:20-385`). The arrangement test exists (:360-385). The seven plain cases the discovery names have rows both with and without `ifRevision`.
- Moving the decode helper above the `switch` would fail the round trips of the reads (:6-18, :173, :201, :309-310, :361-362), so that mistake is already caught.
- The reply reads and writes `dryRun` once. No ready-for-agent Issue names these files: `bug-audit-2026-11-30` 05 names only `CommandResolver.swift`. `bug-audit-2026-12-01` 08 may widen `ArrangementAction`, which Settings shares (`DisplaysPageView.swift:404`, `Engine+Settings.swift:150, :189`), so the Issue's comment about it is right.

## Major

**M1. Criterion 2's "the pair decoded as optional" cannot fail the existing tests, and criterion 1 is never seen failing.** Every existing mutation literal contains `"dryRun"`, and every row decodes the line it just encoded (for example `CommandRequestTests.swift:34`). So `decodeIfPresent(Bool.self, forKey: .isDryRun) ?? false` decodes all of them the same and every test stays green. The invalid-line tests (:278-306) leave out `workspace`, never `dryRun`. Only the new table can catch that edit. The discovery has it right (step 1: a key edit against the existing tests; step 2: `?? false` against the new table), but the Issue merged the two steps into criterion 2. An agent who follows criterion 2 sees no failure, and the new table, the only guard on the decode side, is never shown to work. Replace criteria 1 and 2 with:

> - [ ] **Pinning test first:** a `@Test(arguments:)` table has one literal line per request that carries the pair, without `dryRun`: the 23 plain commands, `profile-add` and `arrangement-save`. Each line is refused (`.invalid`), and the same line with `"dryRun":false` put back decodes as a request. It passes at the base, is seen failing when one decode site reads `dryRun` with `decodeIfPresent(...) ?? false`, and is committed as `test:` before any change to `Sources/`.
> - [ ] **The existing wire tests are seen to guard the encode side:** one deliberate wrong edit, `dryRun` written only when true or written under another key, fails the existing literal tests and is then reverted. The notes name the failing test.

## Minor

**m1. A row can pass for the wrong reason.** At the base every row passes whatever it holds. A row with a typo in another key or a missing required field is also `.invalid`. The "put back `dryRun`" half of M1's text closes this: prepending `"dryRun":false,` after the opening `{` is enough. No helper is needed.

**m2. "Each of the 25 requests" can be read as 25 enum cases or as 33 wire names** (profile 7 and arrangement 3: `CommandRequest.swift:160-172` without the `-list` and `-show` reads). M1's text names the 25 rows. One row per family is enough because each family decodes through one helper (:371, :380).

## Nit

**n1. Make criterion 3 checkable with grep.** Add: "`forKey: .isDryRun` and `forKey: .ifRevision` each appear twice in `CommandRequest.swift`, once in each helper." Today each appears 50 times.

**n2. Criterion 4 forbids every file outside the request and its tests, but criterion 2 asks for notes.** Add "and this Issue's `work/01/` notes".

**n3. Discovery Risks, last bullet, says the parser's pair "is ticket 02".** Issue 02, decision 4, keeps it in each request build. Replace it with: "The parser repeats `isDryRun: flags.isDryRun, ifRevision: flags.values["--if-rev"]` in each request build (`CommandParser.swift:114-115` and others). Issue 02 leaves them as they are (its decision 4)."

**n4. Discovery, "Defaults taken", cites SW-36 for "no new type".** SW-36 is about struct versus class. SW-30 is enough.

## Not checked

The tuple-returning decode helper was not built or compiled. It leaves each decode site at two lines (a `let` and the two labels), so the request's duplicated-line count from `scripts/health.sh` may drop by only the encode half. Whether `bug-audit-2026-12-01` 08 will change `ArrangementAction`'s cases is unknown.
