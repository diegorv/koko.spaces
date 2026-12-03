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

## Acceptance criteria

- [ ] **Pinning test first:** a table test gives each of the 25 requests as a literal line without `dryRun` and expects the decode to fail. It passes at the base and is committed as `test:` before any change to `Sources/`.
- [ ] **The existing wire tests are seen to guard the change:** one deliberate wrong edit (the pair decoded as optional, or a key renamed) is shown to fail the existing literal tests, then reverted. The Issue's notes say which test failed.
- [ ] **One place:** the request type has one decode helper and one encode helper for the pair, and no request case decodes or encodes `dryRun` or `ifRevision` itself. The two existing helpers use the new ones.
- [ ] **Nothing changes:** every existing test is unchanged and green, and no file outside the request type and its tests changes.

## Comments

- 2026-12-03: Filed from the spec. No `E2E:` line: nothing changes on the desk or on the wire. `bug-audit-2026-12-01` Issue 08 may widen the arrangement request; if it has landed, read the request again before starting.
