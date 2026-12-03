# 01: A request codes its dry-run and if-revision flags through one helper, and the wire stays byte for byte the same

**Status:** ready-for-agent
**Blocked by:** none

**What to build:** Every CLI request that carries the dry-run and if-revision pair decodes and encodes it through one shared pair of helpers on the request type, beside the helpers it already has for the arrangement and profile requests. A new command then writes one call for the pair. The JSON on the socket does not change.

Source: [spec](../spec.md), M1. Discovery: [work/01/discovery.md](../work/01/discovery.md).
Decisions:
- Helpers, not a protocol or a wrapper type: the pair is the same in all 25 requests (dry-run required, if-revision optional), so one decode function and one encode function cover it.
- The eight read requests that carry neither flag are not touched.
- The reply type is not touched: it reads and writes dry-run once.

## Problem and evidence

At eb97bf0a, 25 request cases carry the pair. It is decoded in 23 inline places and inside the two existing helpers, and encoded in 25 places with no helper. There is no variation between the sites. Keys are sorted on the wire, so the order of the encode calls never reaches it.

The spec said the `arrangement` request had no literal wire test. It has one (save, apply, remove, show and the list, each as a literal line and a round trip), so that step is dropped. The gap the discovery found instead: no test shows that a request without `dryRun` is refused.

Multiple displays: nothing here depends on the display count. The requests' display fields are coded as today.

## Acceptance criteria

- [ ] **Pinning test first:** a table test has one literal line per request that carries the pair, without `dryRun`: the 23 plain commands, one profile request and one arrangement request (each of those two families decodes through one helper). Each line is refused, and the same line with `"dryRun":false` put back decodes as a request, so a row cannot pass because of a typo elsewhere in it. The table passes at the base, is seen failing when one decode site reads `dryRun` as optional with a default, and is committed as `test:` before any change to `Sources/`.
- [ ] **The existing wire tests are seen to guard the encode side:** one deliberate wrong edit (`dryRun` written only when true, or under another key) fails the existing literal tests and is then reverted. The Issue's notes name the failing test. The existing tests cannot catch a decode that became optional, since every literal they hold has `dryRun`; only the new table does.
- [ ] **One place:** the request type has one decode helper and one encode helper for the pair, and no request case decodes or encodes `dryRun` or `ifRevision` itself. The two existing helpers use the new ones. A search of the request file finds each of the two keys used twice, once in each helper (50 times today).
- [ ] **Nothing changes:** every existing test is unchanged and green, and no file changes outside the request type, its tests and this Issue's `work/01/` notes.

## Comments

- 2026-12-03: Filed from the spec. No `E2E:` line: nothing changes on the desk or on the wire. `bug-audit-2026-12-01` Issue 08 may widen the arrangement request; if it has landed, read the request again before starting. Whichever of Issues 01 and 02 merges second runs `scripts/health.sh` and fills the parser and request rows of the README's measures.
