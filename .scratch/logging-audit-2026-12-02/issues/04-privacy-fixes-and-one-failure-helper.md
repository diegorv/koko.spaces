# 04: No path, slot name, profile name or error text is logged public, and every error line shows type, domain and code

**Status:** wontfix
**Blocked by:** none

**What to build:** The log lines listed below stop putting paths, slot and profile names and error descriptions in their public part. One helper formats any `Error` as `<Type> <domain> <code>` for the public part and keeps its description for the private part, and the places that build that text by hand use it. `SettingsError`, `RuntimeStateError` and `SettingsWritePreparationFailure` get stable error codes, as `AccessibilityError` has had since b78e571e.

Source: logging audit 2026-12-02 ([report](../report.md), section 8, Issue 04)
Decisions: D5 (bundle ids stay public in failure lines only, recorded in SW-28 as a named exception) and D11 (indexes public, names private; the `announce on <screen>` display name stays public because the oracle parses it): both recommended, open at triage.

## Problem and evidence

Public interpolations that leak (SW-28), all in bare `Logger` calls today:

| Where | What is public | Change |
|---|---|---|
| `Sources/KokoPlatform/Engine/Engine+Termination.swift:33-34` | The combination (slot names) and the profile name. The store shows "quit saved the arrangement of Alienware,built-in in profile home". `EventLogLine.swift:149` says the combination stays out of public text | Names private (D11). A profile index in the public text comes with P1-25 in Issue 12 |
| `Sources/KokoPlatform/Engine/EffectDispatcher.swift:233` | The pointer point (`.debug`) | Private |
| `Sources/KokoPlatform/CommandSocket/LiveCommandSocketServer.swift:65, 147` | The socket path, which contains the account name | Private |
| `LiveCommandSocketServer.swift:71, 320` | `\(error)` | Type, domain and code public through the helper, the description private |
| `Sources/KokoPlatform/EventLogFile/EventLogFile.swift:108` | The error text, with the home path | The same |
| `Sources/KokoPlatform/Settings/LiveSettingsFile.swift:63-65, 68-69` | `String(describing: error)` of a `DecodingError`, which can hold a typed modifier name. The comment above it says it never holds a path, which is not the point: it holds the value at fault | The same. This is the text half of P1-36 |
| `EffectDispatcher.swift:287-289` (`failureSummary`, :333-343) | The bundle id. The parking spec allows it on purpose, and SW-28 lists bundle ids as private | Unchanged under D5 (b), and SW-28 names the exception. Under D5 (a) it moves to the private part |
| `Sources/KokoPlatform/HUD/LiveHUD.swift:52` | `announce on <screen localizedName>`, a macOS display name | Unchanged under D11 (b): the oracle parses it (`e2e/src/oracles/events.ts:40`). SW-28 records the exception, in Issue 20 |

Not in the report's table, same pattern: `Sources/KokoPlatform/LoginItem/LaunchAtLogin.swift:54-55` and `Sources/KokoPlatform/Setup/TCCAccessibilityEntryResetter.swift:21` print `error.localizedDescription` public. Triage decides whether they join this Issue.

P1-41, the failure helper. Four places format an error by hand, three of them the same way and one without type or domain:

| Where | Today |
|---|---|
| `LiveSettingsFile.swift:170-176` (`log`) | `<message>: <Type> <code>`, description private |
| `Engine+RuntimeState.swift:138-144` (`log`) | the same |
| `EffectDispatcher.swift:285-289` | the same, in the `effect not carried out` line |
| `Engine+VariantRecovery.swift:37-40` (`reportMirrorProblem`) | `<action> (error <code>)`: no type, no domain. Its callers are a failed settings write (`Engine+Settings.swift:309-311`), a failed variant archive (`Engine+VariantRecovery.swift:70`) and a mirror that cannot be verified (:109) |

`(error as NSError).code` of a Swift enum error is its case index, so the code changes when someone reorders the cases. `SettingsError` (`Sources/KokoCore/Settings/SettingsError.swift`) and `RuntimeStateError` (`Sources/KokoCore/RuntimeState/RuntimeStateError.swift`) are such enums, and so is `SettingsWritePreparationFailure` (`LiveSettingsFile.swift:6-8`). `AccessibilityError` has `CustomNSError` since b78e571e (`Sources/KokoPlatform/Accessibility/AccessibilityError.swift:15-24`), which is why it is not in scope. `CancellationError` has the same index problem but is not ours; Issue 05 marks a cancelled effect with `cancelled`.

The report's line for a failed write is `<action> failed: <Type> <domain> <code> errno <e> stage <s>`. Here `errno` is the POSIX code when the error or its underlying error is one, and `stage` is `prepare` for `SettingsWritePreparationFailure` and `write` otherwise.

## Acceptance criteria

- [ ] At the sites in the first table, no path, slot name, profile name or error description is in a `.public` interpolation. Checked by reading each site, since a `Logger` call cannot be read back in a test.
- [ ] One helper turns an `Error` into a public part, `<Type> <domain> <code>` (with `errno <e>` when there is one), and a private part, the error's description. It returns the two parts, so a test can assert where a path ends up. The four hand-written places above use it, and `reportMirrorProblem` prints type, domain and code.
- [ ] `SettingsError` and `RuntimeStateError` have stable codes through `CustomNSError`: explicit numbers per case, not the case index, so reordering the cases changes nothing. `SettingsWritePreparationFailure` has a stable code too, or the helper reports its `cause`.
- [ ] Under D5 (b) the `effect not carried out` line still has the bundle id in its public part, and `EffectFailureSummaryTests` still pass. Under D5 (a) it moves to the private part.
- [ ] Tests, written first and seen failing:
  - [ ] the helper for each error type: a `CocoaError` with a file path (the path is only in the private part), a `POSIXError` (errno shown), a `DecodingError`, `SettingsError`, `RuntimeStateError`, `SettingsWritePreparationFailure`, `AccessibilityError` (the AXError code, as `AccessibilityErrorTests` asserts), `CancellationError`;
  - [ ] the codes of `SettingsError` and `RuntimeStateError` are fixed numbers, one test per case.

## Comments

- 2026-12-02: Filed from the logging audit at 62443f28. Line numbers are at that commit. Not reproduced live.
- 2026-12-02: The report also gives the full shape of the settings decode line (`settings unreadable, set aside: <keyNotFound schemaVersion/typeMismatch at barTopInset/…>`, keys only). That is P1-36 in Issue 14. This Issue only stops the public echo of the error text. Nothing here depends on a display.
- 2026-12-03: Closed as `wontfix` on the owner's choice, after the review of the remaining Issues against the code at b5214e59 ([review](../work/review-2026-12-03/review.md)). Its remaining slice moved to Issue 29. Issue 22 made every path, slot and profile name and error description private, and added `EventLog.logError` (type and code public, description private). Moved to 29: `reportMirrorProblem` through `logError`, and the day file's own append error, which still puts the home path in the public unified log. The SW-28 clause on the one public bundle id moved to Issue 20. Dropped: stable codes for `SettingsError` and `RuntimeStateError` (two cases each, and the private part names the case), the `SettingsWritePreparationFailure` code (its caller unwraps `cause`), domain and errno in the public part, the per-error-type tests, and a private pointer point (a `.debug` line that never reaches the file).
