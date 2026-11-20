# 08: The fingerprint grows

**What to build:** no matching changes yet. The fingerprint (Sources/KokoCore/Workspace/Fingerprint.swift:3-11, today `app` and `title`) gains what the re-match (09, 03) reads, and a pure function normalizes titles ([spec](../spec.md), Implementation Decisions, the fingerprint bullet).

- **`document`**: the window's AX document (`AXDocument`, a file URL string that document-based apps report; most apps report none). The Platform reads it next to the title in `AccessibilityElement.windowCandidates` (Sources/KokoPlatform/Accessibility/AccessibilityElement.swift:29-34), through the same `string(_:_:)` helper (:134-136), into a new `WindowCandidate.document: String?` (Sources/KokoCore/Events/WindowCandidate.swift). A window that joins takes it from its candidate, as it takes the title (WorkspaceState+Membership.swift:14); `refresh` then sets it the way it sets the title (WorkspaceState+Observed.swift:261): only a non-empty value replaces the stored one.
- **`subrole`**: taken from the candidate when the window joins (`joinActiveWorkspace`, WorkspaceState+Membership.swift:14), and refreshed with the title when the candidate's subrole is non-nil.
- **In a missing member's snapshot only** (Issue 01 copies the tracked window's fingerprint into `Member.fingerprint` before the record is dropped; this Issue adds two fields to that copy):
  - `frame`: the window's last frame (the frame of `.shown(frame:)` or of `.parked(lastShown:)`) as fractions of the visible frame of the display the record names (`TrackedWindow.display`, looked up in the state's displays), computed with `ZoneGeometry.fraction(of:in:)` (Sources/KokoCore/Zones/ZoneGeometry+Fraction.swift:8-15) and stored as a `ZoneRect` (Sources/KokoCore/Zones/ZoneRect.swift:3-4, "fractions of a display's visible frame"), plus that display's id. Nil when the display is unknown or has no size.
  - `creationOrder`: the window's 0-based rank among the tracked windows of its bundle id, sorted by CoreGraphics window id ascending (`binding.windowID`).

  A tracked window stores neither: 09 derives both from `visibility`, `display` and `binding.windowID`, so moving or closing a window writes nothing new.
- **The normalized title is not stored.** `TitleNormalization.normalized(_ title: String?) -> String?`, a pure function in Sources/KokoCore/Workspace/TitleNormalization.swift, derives it when needed. Starting rules (tuning values; if the agent changes one, the new rule is recorded under Comments):
  1. Trim surrounding whitespace.
  2. Remove a leading unread counter `(n) ` and a trailing ` (n)`, where n is 1 to 4 digits: "(3) Inbox" and "Inbox (12)" give "Inbox".
  3. Remove a trailing browser suffix: a separator (" - ", " — " or " – ") followed by one of Google Chrome, Chromium, Brave, Microsoft Edge, Mozilla Firefox, Firefox, Arc, Vivaldi, Opera, Safari, through the end of the title. "Docs - Google Chrome - Work" gives "Docs". The rule is the same for every app, whatever its bundle id.
  4. A title that is empty after these rules normalizes to nil.
- **Persisted with no migration step.** Every new field is optional, and `Fingerprint.init` gives each a nil default, so `Fingerprint(app:title:)` call sites compile unchanged. A synthesized `Decodable` decodes a missing optional as nil, as `TrackedWindow.parkedTopLeft` already does (TrackedWindow.swift:13-20, tested at RuntimeStateCodecTests.swift:177-194). `RuntimeStateCodec.migrations` stays empty (RuntimeStateCodec.swift:13) and `schemaVersion` stays 1, so RuntimeStateCodecTests `the JSON has a top-level schema version, sorted keys and pretty printing` (:87-99, expects 1) and `a schema version other than the current one, with no migration to it, is undecodable` (:222-230, arguments `[0, 2, 99]`) stay unchanged (SW-35).
- **Written debounced.** A change to titles and documents only is written the way a title-only change is today: `withoutTitles` (Sources/KokoCore/RuntimeState/RuntimeStateChange.swift:30-36) also clears every tracked window's `document`, so the Engine's 3 s delay (Sources/KokoPlatform/Engine/Engine+RuntimeState.swift:8, :42-46) and its flush when the session locks (:50-52) cover it. The case keeps the name `titlesOnly`; only its doc comment (:5) changes, so no test is edited.
- **Never while the session is locked**: already true. `observe` ignores a locked observation entirely (WorkspaceState+Observed.swift:25), pinned by ObservedTests `while the session is locked a window missing from the observation keeps its membership and a new window does not join` (:633-646, `state == before`). Nothing to build.

**Files:** Sources/KokoCore/Workspace/Fingerprint.swift, Sources/KokoCore/Workspace/TitleNormalization.swift, Sources/KokoCore/Events/WindowCandidate.swift, Sources/KokoCore/Workspace/WorkspaceState+Observed.swift, Sources/KokoCore/Workspace/WorkspaceState+Membership.swift, Sources/KokoCore/RuntimeState/RuntimeStateChange.swift, Sources/KokoPlatform/Accessibility/AccessibilityElement.swift, Tests/KokoCoreTests/TitleNormalizationTests.swift, Tests/KokoCoreTests/ObservedTests.swift, Tests/KokoCoreTests/RuntimeStateCodecTests.swift

**Files, in detail:**
- Sources/KokoCore/Workspace/Fingerprint.swift
- Sources/KokoCore/Workspace/TitleNormalization.swift (new)
- Sources/KokoCore/Events/WindowCandidate.swift
- Sources/KokoCore/Workspace/WorkspaceState+Observed.swift
- Sources/KokoCore/Workspace/WorkspaceState+Membership.swift (and wherever Issue 01 takes the snapshot)
- Sources/KokoCore/RuntimeState/RuntimeStateChange.swift
- Sources/KokoPlatform/Accessibility/AccessibilityElement.swift
- Tests/KokoCoreTests/TitleNormalizationTests.swift (new)
- Tests/KokoCoreTests/ObservedTests.swift, Tests/KokoCoreTests/RuntimeStateCodecTests.swift and Issue 01's missing-member tests (new cases only)

**Blocked by:** 01

**Status:** needs-info

**Notes:**

- Why needs-info: only Q7 (below). Under (a) or (b) this Issue is ready-for-agent as written; under (c) the subrole bullet and its half of the second criterion go. Every other field, where it is set and how it is persisted are fixed above. The normalization list is a starting set, as the park-point tolerance was in mvp-01-hardening #01; the owner can veto it before the run.
- Fractions of the visible frame, not of the full display frame: that is what `ZoneRect` and `FractionRect` mean today (ZoneRect.swift:3, FractionRect.swift:3-4), and `ZoneGeometry.fraction(of:in:)` already computes it. 09 compares the same fractions.
- Whether browsers put their name in the AX title at all was not checked on a real Mac. If they do not, rule 3 does nothing.
- One more AX attribute read per window per scan, under the existing messaging timeout (AccessibilityElement.swift:26, SW-6). Its cost was not measured.
- A document is a file path that contains the user name. It is never logged with `privacy: .public` (SW-28), and it is not added to the bar snapshot (ADR-0009) or the Debug window list.
- The `AXDocument` read is not unit-tested. There is no fake AX element (Platform fakes sit above AX, Tests/KokoPlatformTests/Support/FakeWindowSystem.swift), and SW-22 says a test that mocks the AX boundary proves nothing. It is checked by hand (SW-24): the agent writes "AXDocument read not checked on a real Mac" under Comments, and MVP 02's release gate item 2 covers it through re-matching.
- Creation order by ascending CoreGraphics window id assumes ids are handed out in increasing order within one boot. Apple does not document this; the assumption is from memory, not from a source. No other source records creation order: the CG list is read with `.optionAll` (Sources/KokoPlatform/WindowSystem/WindowListReader.swift:12), whose order is undocumented (LiveWindowSystem.swift:123-124).
- **Test first**: run the new tests and see them fail before the change. Every existing test passes unchanged; if one has to be edited, stop and report.

**Rules:** SW-6, SW-20, SW-22, SW-23, SW-24, SW-28, SW-35.

- [ ] Table tests (`@Test(arguments:)`) for `TitleNormalization.normalized`: each rule alone; rules combined ("(3) Inbox - Google Chrome" gives "Inbox"); a title that is only a counter gives nil; a dash that is not a browser suffix stays ("Draft - v2"); nil and "" give nil.
- [ ] Reducer tests: an observation with a non-empty document sets the tracked window's `fingerprint.document`, and nil or "" leaves it unchanged; a joining window's fingerprint takes its document and its subrole.
- [ ] A reducer test on Issue 01's path: when Terminal quits with windows 11 and 12 tracked, each missing member's snapshot holds its document, subrole, frame as fractions of its display's visible frame with that display's id, and creation order 0 and 1.
- [ ] `runtimeStateChange` tests: a change to a document alone is `titlesOnly`; a change to a frame is `other`.
- [ ] A codec test: a runtime-state file without the new fields decodes with them nil, and a state that has them round-trips.
- [ ] Every existing test passes unchanged.
- [ ] The typecheck check and the full suite pass.

**Open for the owner** (numbered as in the triage report; the same question is open on 09):

- **Q7. Subrole.** (a) A pair whose subroles are both known and differ never pairs in 09, so a dialog never takes a standard window's place; this Issue stores it as written. (b) Subrole is not used for matching; this Issue stores it for no reader. (c) Subrole is dropped from this Issue, and the spec's fingerprint bullet loses it.

## Comments

- 2026-11-19, triage: the owner chose the full split (15 Issues). The original Issue 03 became 08 (this Issue, the fingerprint fields), 09 (the scored assignment) and 03 (relaunch re-matches).
