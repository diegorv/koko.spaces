# 07: The bar snapshot lists missing apps

**What to build:** the bar snapshot (`snapshot.json`, [ADR-0009](../../../../docs/adr/0009-bar-bridge-before-the-cli.md), `.scratch/bar-bridge/`) lists the apps of a workspace's missing members too, the owner's choice recorded in `.scratch/bar-bridge/spec.md:100`. Each entry of a workspace's `apps` gains `missing`: true when every member of that app in the workspace has no window, false otherwise, present on every entry. The field is added within `protocolVersion` 1. The bar-bridge Contract shows it.

**Files:** Sources/KokoCore/BarSnapshot/BarSnapshot.swift, Tests/KokoCoreTests/BarSnapshotTests.swift, .scratch/bar-bridge/spec.md

**Files, in detail:**
- Sources/KokoCore/BarSnapshot/BarSnapshot.swift
- Tests/KokoCoreTests/BarSnapshotTests.swift
- .scratch/bar-bridge/spec.md (the Contract example :24-37, the `apps` bullet :43, and the open question :100)

**Blocked by:** 01
**Also needs (other feature):** the bar's reader in the owner's dotfiles (`.scratch/sketchybar-v2b/spec.md` there, outside this repository) ignores an unknown key in an `apps` entry, or reads `missing`, before this ships. The owner checks it; nothing in this repository can.

**Status:** needs-info

**Notes:**

- Why needs-info: only the Also-needs line. The owner has not yet checked the bar's reader in the dotfiles; this Issue is ready-for-agent once the owner confirms it. The exact-JSON test change is approved (Comments).
- **Test first**, in KokoCore with fake states built by Issue 01's rule (a quit under show). Run the tests and see them fail before the change.
- **Where the code changes, at 010992d:** `BarSnapshot.init(state:pid:appName:)` keeps only members with a window (`BarSnapshot.swift:70`), as the `apps` doc says (`:27-28`). `App` (`:10-19`) holds `bundleId` and `appName` and gains `missing: Bool`. The synthesized `Codable` writes it; with `.sortedKeys` (`:90-94`, SW-32) it comes after `bundleId`. Entries stay one per bundle id, ordered by bundle id (`:73`).
- **App names:** `appName` for an app that is not running comes from its bundle's display name (`Sources/KokoSpaces/KokoSpacesApp.swift:93-105`), and the bundle id stands in when there is none (`BarSnapshot.swift:74`). No change.
- **Existing tests:** three tests build `BarSnapshot.App` literals for workspaces with no missing member (`BarSnapshotTests.swift:42`, `:77-78`, `:94`). `App.init` takes `missing` with a default of `false`, so they stay unchanged and still pass. The exact-JSON test `a small state encodes to the Contract's JSON with null for an unnumbered workspace` (`:100-143`) compares the whole `encoded()` string, so its Terminal entry gains `"missing" : false`. Any other existing test that fails: stop and ask.
- The `window != nil` filter was left untested by the bar bridge because MVP 01 had no windowless member (`.scratch/bar-bridge/work/02/review.md:11`); the rows below now cover it.
- Issue 06 makes a member missing while its app runs, its window on another display. This Issue counts every member with no window, those included, as the owner confirmed for Issue 15; Issue 15 owns the other rules for such members. A workspace whose policy is forget never holds a member without a window (Issue 01), so its entries are always `missing: false`.
- **Approved by the owner** (Comments): the exact-JSON test at `BarSnapshotTests.swift:100` gains `"missing" : false` in its one `apps` entry, and every other line stays.

**Rules:** SW-20, SW-23, SW-32; ADR-0009.

- [ ] The tests fail first, then pass.
- [ ] A `BarSnapshot` table test: a workspace with one missing Chrome member lists Chrome with `missing: true`; with one Chrome window open and one Chrome member missing, one Chrome entry with `missing: false`; with only open windows, every entry has `missing: false`.
- [ ] The exact-JSON test at `BarSnapshotTests.swift:100` gains `"missing" : false` in its one `apps` entry and changes in nothing else, and the decode round trip in it still passes.
- [ ] `.scratch/bar-bridge/spec.md` shows `missing` in the Contract's example and in the `apps` bullet, and its open question at :100 points at this Issue and says the field is added.
- [ ] Every other existing test passes unchanged.
- [ ] The typecheck check and the full suite pass.

## Comments

- 2026-11-19, triage: split out of Issue 01 with the bar-bridge Contract change and the check of the bar's reader (full split into 15 Issues; new parts take 07-15). Blocked by 01, which creates the missing members.
- 2026-11-20, owner: approved: the exact-JSON test at `BarSnapshotTests.swift:100` gains `"missing" : false`.
- 2026-11-20, owner: the dotfiles reader is not checked yet; the owner checks it later. The Also-needs line stays, and this Issue stays needs-info until the owner confirms.
