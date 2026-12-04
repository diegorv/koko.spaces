# Logging audit: core-settings-runtime-hotkeys (KokoCore)

Slice: settings codec and model, runtime-state codec and change classifier, variant mirror, hotkeys, eligibility, parking geometry, trust and setup models. All 27 files were read in full. The slice has no `os` import and no log call (KokoCore is a pure reducer, ADR-0002), so section 2 is empty by construction. Section 2 therefore also lists the callers outside the slice that are the only place these files' failures can be logged today, because that is where the slice's decisions surface or are lost.

Code was read, not run. Where a gap says "by reading", the failure path was traced in the source and not reproduced.

## 1. Files read (line counts)

| File | Lines |
|---|---|
| Sources/KokoCore/Settings/AppRule.swift | 106 |
| Sources/KokoCore/Settings/SettingsCodec.swift | 79 |
| Sources/KokoCore/Settings/SettingsError.swift | 7 |
| Sources/KokoCore/Settings/TemplateNameRefusal.swift | 9 |
| Sources/KokoCore/Settings/UserSettings+Codable.swift | 143 |
| Sources/KokoCore/Settings/UserSettings+Templates.swift | 62 |
| Sources/KokoCore/Settings/UserSettings.swift | 145 |
| Sources/KokoCore/Settings/VariantDefinition.swift | 47 |
| Sources/KokoCore/Settings/VariantSeat.swift | 62 |
| Sources/KokoCore/Settings/WaitingPlaceSettings.swift | 82 |
| Sources/KokoCore/RuntimeState/RuntimeStateChange.swift | 50 |
| Sources/KokoCore/RuntimeState/RuntimeStateCodec.swift | 96 |
| Sources/KokoCore/RuntimeState/RuntimeStateError.swift | 8 |
| Sources/KokoCore/RuntimeState/VariantMirror.swift | 55 |
| Sources/KokoCore/Hotkeys/HotkeyBinding.swift | 15 |
| Sources/KokoCore/Hotkeys/HotkeyRecording.swift | 9 |
| Sources/KokoCore/Hotkeys/HotkeyRow.swift | 99 |
| Sources/KokoCore/Hotkeys/HotkeySettings+Codable.swift | 57 |
| Sources/KokoCore/Hotkeys/HotkeySettings.swift | 133 |
| Sources/KokoCore/Hotkeys/KeyCombination+Codable.swift | 26 |
| Sources/KokoCore/Hotkeys/KeyCombination+Modifiers+Codable.swift | 26 |
| Sources/KokoCore/Hotkeys/KeyCombination.swift | 66 |
| Sources/KokoCore/Eligibility/Eligibility.swift | 63 |
| Sources/KokoCore/Parking/ParkingCorner.swift | 11 |
| Sources/KokoCore/Parking/ParkingGeometry.swift | 76 |
| Sources/KokoCore/Trust/AccessibilityTrust.swift | 10 |
| Sources/KokoCore/Setup/SetupWindowModel.swift | 20 |
| Total | 1562 |

To judge the gaps I also read the callers of these files (not part of the count): `Sources/KokoPlatform/Settings/LiveSettingsFile.swift`, `Engine/Engine+RuntimeState.swift`, `Engine/Engine+VariantRecovery.swift`, `Engine/Engine+Templates.swift`, `Engine/Engine+Settings.swift`, `Engine/EventLogLine.swift` (lines 125-160), `Hotkeys/HotkeyService.swift`, `Hotkeys/CarbonHotkeyRegistry.swift`, `KokoSpaces/SettingsWindowView.swift` (205-235), and the call sites in `KokoCore/Workspace/WorkspaceState+{Observed,Relaunch,Handle,Switch,Reorder}.swift`.

## 2. Existing logs

No log call exists in the slice (0 rows). The rows below are outside the slice. They are the only logs on the slice's failure paths, so any change in the slice has to be judged against them. All are bare `Logger`s, so none reaches the day file.

| file:line | category | level | public part | private part | day file? | problem |
|---|---|---|---|---|---|---|
| KokoPlatform/Settings/LiveSettingsFile.swift:63 | settings | error | "hotkeys in settings unreadable, using the defaults: " + `String(describing: DecodingError)` | none | no | Text is good (it carries the coding path). It does not say that all 13 hotkeys were reset because of one bad entry. The doc comment (line 20-21: "the file keeps them, so the hand edit can be fixed") is contradicted by `save`, see gap 10. The decoding error can contain a user-typed string (the unknown modifier name); that is public here. |
| LiveSettingsFile.swift:68 | settings | error | "variants in settings unreadable, ignored: " + describing error | none | no | Same. Says "ignored" but not that the next `reconcile` then sees `settings.variants == [:]` (gap 09). |
| LiveSettingsFile.swift:82 | settings | error | "hotkeys in settings unusable, using the defaults: <keys.name> is bound twice / no modifier / ..." | none | no | Names the combination but not the two rows that clash (gap 18). |
| LiveSettingsFile.swift:143 (via `log` at 173) | settings | error | "settings unreadable, set aside: <ErrorType> <code>" | the error text | no | `SettingsError` is a Swift enum, so `NSError.code` is the case index (0 for `unsupportedSchemaVersion(n)`, 1 for `notAnObject`). The version number and, for `DecodingError`, the key that failed are only in the private part. The logged code is not the diagnosis (gap 06). |
| LiveSettingsFile.swift:149 | settings | error | "settings not set aside: ..." | error text | no | Same code problem. After it, koko returns defaults and does not write. The bad file stays and the next launch repeats. |
| LiveSettingsFile.swift:165 | settings | error | "settings not written: ..." | error text | no | OK. No success line exists for any settings write. |
| Engine/Engine+RuntimeState.swift:21 (via `log` at 141) | runtime-state | error | "runtime state unreadable, set aside: <type> <code>" | error text | no | Same enum-code problem. `RuntimeStateError.unsupportedSchemaVersion(1...5)` all log `RuntimeStateError 0` (gap 07). |
| Engine+RuntimeState.swift:25 | runtime-state | error | "runtime state not set aside" | error text | no | OK. |
| Engine+RuntimeState.swift:95 | runtime-state | error | "runtime state not written" | error text | no | OK. No line for a successful write (gap 22). |
| Engine/Engine+VariantRecovery.swift:39 (`reportMirrorProblem`) | variant-recovery | error | action text + "(error <code>)" | none | no | Code only, no type. `NSError.code` of an enum Error is a case index, so `SettingsWritePreparationFailure.cause` information is lost. |
| Engine+VariantRecovery.swift:63 | variant-recovery | notice | "Variant recovery copies: <path private>." + " Reapply independent edits for workspace numbers N." | the archive path | no | Good. Lacks what was applied, what was dropped and why (gap 09). |
| Engine+VariantRecovery.swift:103 | none | none | HUD only ("Variant settings changed during recovery...") | | no | A reconcile decision with no log line at all. Outside the slice, but it is the `settleUncertainMirror` branch that returns false. |
| Hotkeys/CarbonHotkeyRegistry.swift:57 | hotkeys | error | "Hotkey <keyCode> not registered: status <OSStatus>" | none | no | Names the key code, not the combination or the event. `KeyCombination.name` is already non-sensitive (gap 18). |

## 3. Gaps, by priority

A recurring mechanism is described once in section 4 (A: decode notes; B: decision journal). Gaps refer to it.

### P1

#### core-settings-runtime-hotkeys-01 | UserSettings+Codable.swift:21-26, 29-30, 42, 53-78 | `init(from:)` fallbacks
- Silent today: a value that is the wrong type, negative, not finite, or over the cap becomes the built-in value with no trace: `focusBorderColor` (bad colour means no border, line 21 and 24), `focusBorderWidth` (25), `accordionPadding` (29-30), `waitingPlaceSeconds` (53-55), `provisionalPlaceSeconds` (56-58), `fillFrameTolerance` (61-64), `restoreBurstSeconds` (66-68), `restoreBurstGapSeconds` (69-71), `restoreBurstStartSeconds` (72-74), `pointerFollowsDisplay` (76-78), `variantMirrorReceipt` (42, `try?` gives nil). A missing key and a rejected key look the same afterwards. Only `hotkeys` and `variants` have a reason, through `decodeReportingHotkeys`.
- Bug not diagnosable today: the owner writes `"restoreBurstGapSeconds": "30"` (a string) or `90000` (over one day). koko runs with 10 s. After a reboot the restore burst closes early and a late window does not land in its waiting place. Nothing says the key was rejected. Same for `"focusBorderColor": "red"`: the border disappears and the log is silent. A bad `variantMirrorReceipt` makes `receiptMatches` false at launch and changes the reconcile base (gap 09).
- Proposed line (mechanism A; logger: LiveSettingsFile.load, source: the decode notes next to `settings`):
  - category `settings`, `.error`, one line per rejected key: `settings.json "<key>" rejected (<wrongType|outOfRange|notFinite|badColour>), using <default>`. `key` and the default are public (they are fixed names and numbers). The rejected value goes to the private part only if it is a string; a number is a config value and may be public.
  - plus one `.notice` summary `settings.json loaded: N keys fell back to defaults [k1, k2]`, and `.info` `settings.json loaded schemaVersion 1 keys 19 missing 3 [..]`. A missing key logs at `.info` only.
- Day file: yes (once the `settings` category goes through EventLog).
- Volume: rare, at most once per launch.

#### core-settings-runtime-hotkeys-02 | UserSettings+Codable.swift:43-50, 81-111 | profiles, activeProfile, legacy preferredDisplays
- Silent today: `profiles` is all-or-nothing. One bad profile makes `try?` return nil and the whole list is `[]` (line 46). An `activeProfile` that names no profile is none (50). A legacy `preferredDisplays` entry is dropped when its key is not a number 1-9 or its value does not parse (106-107), or when no profile rule holds the display's UUID (94 leaves the slot nil). The next save writes the reduced list.
- Bug not diagnosable today: after a hand edit, every workspace lands on the wrong display or on an unclassified one, because the profile rules and slots are gone. The log shows nothing at all about it. Changing `activeProfile` by a typo is the same.
- Proposed line (mechanism A, logger LiveSettingsFile.load): `.error` `settings.json profiles unreadable (<DecodingError path>), all N profiles dropped`; `.error` `settings.json activeProfile matches no profile, none active` (name private); `.notice` `settings.json legacy preferredDisplays: moved M, dropped D`. For a path give keys and indices only, no values.
- Day file: yes. Volume: rare.

#### core-settings-runtime-hotkeys-03 | AppRule.swift:89-95, 98-105 | `AppRule.decode`
- Silent today: a missing key or a non-list gives no rules (line 90); an entry that does not decode (103), names a workspace outside 1-9, has an empty app, or repeats an app (93) is dropped. The next save (`take` keeps `onDisk`'s decoded rules) rewrites the file without them, so the hand edit is gone for good, by reading.
- Bug not diagnosable today: the owner adds a rule `{"app": "com.google.Chrome", "workspace": 12}`. A new Chrome window joins the shown workspace and no rule applies. Nothing logs that the rule was dropped, and the file is cleaned on the next unrelated save.
- Proposed line (mechanism A): `.error` `settings.json appRules[<index>] dropped (<undecodable|numberOutOfRange|emptyApp|duplicateApp>)` per entry, public: index and reason. The workspace number is public; the bundle id is private. Summary `.notice` `settings.json appRules kept K of N`. `.error` `settings.json appRules is not a list, none read` for the non-list case.
- Day file: yes. Volume: rare.

#### core-settings-runtime-hotkeys-04 | VariantSeat.swift:35-51, VariantDefinition.swift:31-38 | seat and accordion decode drops
- Silent today: a seats entry that does not decode, that names no zone (zone < 1 or > the variant's zone count), that repeats an app already seated, or that ends with no app is dropped (lines 38-50). A zone named twice merges into the first entry. `TemplateAccordion.decode` does the same for accordions (out of slice, called at VariantDefinition:36). `zones` and `name` are strict: one bad variant throws and the whole `variants` entry is lost (reported at LiveSettingsFile:68, which says only the error).
- Bug not diagnosable today: after editing settings.json by hand while koko is quit, an app no longer opens in its zone. The seat was dropped because the zone number was one too high, and no line says which.
- Proposed line (mechanism A): `.error` `settings.json variants[<number>][<variantIndex>].seats[<i>] dropped (<undecodable|zoneOutOfRange|duplicateApp|noApp>)`, plus `.notice` `settings.json variants[<number>] loaded N variants, dropped S seats, A accordions`. Bundle ids private. The `variants` all-or-nothing case: log `variants[<number>][<i>] unreadable at <path>` using the existing re-decode.
- Day file: yes. Volume: rare.

#### core-settings-runtime-hotkeys-05 | VariantSeat.swift:22-28 | `arrangementSeats(_:on:)`
- Silent today: "a number past them is dropped" (line 24). It runs when a definition is adopted onto a zone layout (`WorkspaceState+VariantDefinitions.swift:81`, `:114`). The decode filter (04) uses the variant's own zone count, so a seat can pass decode and still be dropped here when the layout has fewer zones than the definition's `zones` (e.g. display change). No effect, no line.
- Bug not diagnosable today: after a replug an app stops landing in its zone. The seat was dropped when the definition was adopted onto the smaller layout, and nothing shows the loss.
- Proposed line (mechanism B, journal note from the reducer; logger Engine, source `state.journal` read after `handle`): `.notice` `variant seats dropped workspace <number> variant <index>: zone <n> beyond <count> zones, apps <k>`. Return `(seats, dropped: [VariantSeat])` from the function so the call site can note it. Bundle ids private.
- Day file: yes. Volume: rare (per adoption).

#### core-settings-runtime-hotkeys-06 | SettingsCodec.swift:43-58, SettingsError.swift:2-6, UserSettings+Codable.swift:27, 31 | fatal decode errors and their text
- Silent today: five ways make the whole file unreadable and it is set aside as `.bad`, all settings reset: no or wrong-typed `schemaVersion` (43), `unsupportedSchemaVersion` (45), `notAnObject` (50), a wrong-typed `barTopInset` (27) or `templates` (31, strict, so one bad template kills everything), and a wrong-typed `focusBorderColor`/`focusBorderWidth` (21-22, `decodeIfPresent` throws on a type mismatch even though the comment says a bad colour is no border). The platform logs `<Type> <NSError.code>` publicly and the text privately (LiveSettingsFile.swift:173). For `SettingsError` the code is the enum case index.
- Bug not diagnosable today: `"barTopInset": "20"` (a string) wipes templates, hotkeys, rules and variants into settings.json.bad. The log is `settings unreadable, set aside: DecodingError 4864`, and the key is only in the private part. After the next hand edit the cause cannot be recovered from the log.
- Proposed line: add `package var logReason: String` to `SettingsError` and a core helper `DecodingError.logReason` (kind plus coding-path keys and indices, never values), e.g. `typeMismatch at barTopInset`, `keyNotFound schemaVersion`, `unsupportedSchemaVersion 7 (build reads 1)`. LiveSettingsFile.log appends it as public: `settings unreadable, set aside: <logReason> (<Type> <code>)`. `.error`. Also fix the inconsistency or log it: lenient keys (try?) versus strict keys (try).
- Day file: yes. Volume: rare.

#### core-settings-runtime-hotkeys-07 | RuntimeStateCodec.swift:33-39, 79-86, RuntimeStateError.swift:2-7 | refused runtime state
- Silent today: any file with schemaVersion 1-5 is refused by design (migrations throw `unsupportedSchemaVersion(n)`), one newer than 6 is refused, a non-object is refused. Engine+RuntimeState:21 sets it aside and koko starts from zero (all workspaces, arrangements, variants and waiting places gone). Public text: `RuntimeStateError 0` for every version.
- Bug not diagnosable today: after installing a nightly with a schema bump, all workspaces vanish. The log says `runtime state unreadable, set aside: RuntimeStateError 0`. You cannot tell whether it was an old file (expected), a newer one (a downgrade) or garbage, without the private text.
- Proposed line: `RuntimeStateError.logReason`: `refused schemaVersion <n> (build writes <current>, <older|newer>)`. Engine+RuntimeState.log appends it publicly, `.error` (a deliberate loss, so `.notice` for older versions is arguable). Same helper for a `DecodingError` inside `WorkspaceState` (key path, no values). Add a success line `.notice` `runtime state loaded schemaVersion <n> workspaces <w> windows <k> bytes <b>` at launch.
- Day file: yes. Volume: rare.

#### core-settings-runtime-hotkeys-08 | RuntimeStateCodec.swift:59-61 | `variantMirrorIntent(in:)`
- Silent today: `try? JSONDecoder().decode(MirrorHeader...)` returns nil for an absent intent, a wrong-typed one and a corrupt one alike. `prepareVariantLaunch` (Engine+VariantRecovery:52-56) then takes `base = nil` (or `intent?.base` nil), and `reconcile` goes down the "no base" branch: every settings variant is applied as an edit and the files are archived if they differ.
- Bug not diagnosable today: variants in settings.json overwrite the runtime ones at launch because the intent could not be read. The only trace is a "Variant recovery copies" notice that does not say the base was missing.
- Proposed line: return an enum (`absent`, `present(intent)`, `unreadable(DecodingError)`) or let the caller log. Logger Engine+VariantRecovery.prepareVariantLaunch: `.notice` `variant recovery: mirror intent <absent|unreadable <path>|present id <uuid8>> receiptMatches <bool>`. The UUID prefix is public.
- Day file: yes. Volume: rare (once per launch).

#### core-settings-runtime-hotkeys-09 | VariantMirror.swift:26-42 | `reconcile(base:settings:)`
- Silent today: the whole outcome is returned as `(edits, archive, ambiguousNumbers)` and only `archive` and `ambiguousNumbers` are logged and shown. Decisions with no line: no base, so settings win (27-29); a number skipped because disk equals the runtime or the base (33); an independent edit applied (36); an edit dropped as ambiguous because the workspace identity behind the number changed (35, 38); and by reading, a number the disk lost (`disk == nil`) sets `archive = true` but `result.edits[number] = disk` assigns nil, which removes the key, so no edit is returned. I did not confirm whether that is intended.
- Bug not diagnosable today: "I deleted variants of workspace 3 in settings.json and koko brought them back with a recovery copy". Or "my edit of workspace 2 variants vanished": it was `ambiguous` after a renumber, but the HUD line disappears in seconds and the notice has only the numbers.
- Proposed line (logger Engine+VariantRecovery after `reconcile`; source: extend `Reconciliation` with `decisions: [Int: Outcome]`, `Outcome = noBase | unchanged | applied | ambiguous | removedIgnored`): `.notice` `variant reconcile base <present|absent> numbers <k> applied [1,3] ambiguous [2] ignoredRemoval [4] archive <bool>`, and one `.info` line per number with the outcome. Numbers are public; definition names and apps private.
- Day file: yes. Volume: rare (once per launch).

#### core-settings-runtime-hotkeys-10 | LiveSettingsFile.swift:100 (caller), SettingsCodec.swift:28-30 | `decode` used with `try?`
- Silent today: `save` does `if var onDisk = try? SettingsCodec.decode(existing)`. When it fails, the supplied settings replace the file, with no `.bad` copy and no line. When it succeeds, the dropped rules, seats and hotkey fallbacks of gaps 01-04 and 19 are rewritten as the reduced version. `SettingsCodec.decode` also discards the reporting tuple. `KokoCommand.swift:181` does `try? readSettingsFile().flatMap { try SettingsCodec.decode($0) }`, so the CLI read model shows no settings and no reason.
- Bug not diagnosable today: the owner fixes the typo in `hotkeys` after the "unreadable" error. Before that, any other Settings change rewrote settings.json from koko's memory and the hand edit is gone (the doc comment at LiveSettingsFile:20 says the file keeps them). No line says the file was replaced. This is by reading.
- Proposed line (logger LiveSettingsFile.save): `.notice` `settings save: on-disk file unreadable (<logReason>), replaced with koko's settings fields [..]`; `.notice` `settings save: on-disk <hotkeys|variants|appRules> held entries koko dropped, rewritten`. Also `.info` `settings saved fields [templates] bytes <n>` on success. CLI side: `.error` when `KokoCommand` reads an undecodable file (the CLI has its own logger decision).
- Day file: yes. Volume: per Settings change (rare).

#### core-settings-runtime-hotkeys-11 | Eligibility.swift:30-43, 55-62 | `isManaged` and `passesRule`
- Silent today: a window that is not managed gets `false` and no reason: minimized (line 33, no clock started), `time - first >= settlingTime` (36, the decision is final once five seconds pass), or any one of the conjuncts in `passesRule` (56-61): activation policy not regular, it is koko itself, role not AXWindow, subrole not AXStandardWindow, window id 0, layer not 0, size under 100x50, position not settable. "When in doubt, the window is not managed: it stays visible in every workspace", so this is the commonest cause of "window not moved, not parked, not restored". The Engine line shows nothing about it.
- Bug not diagnosable today: "Slack's window stays visible on every workspace". You cannot tell if its subrole is AXDialog, its AX position is not settable, it was minimized at the first sighting, or it settled after 5 s (an Electron window that turns standard at second 6 is never managed, by reading).
- Proposed line (mechanism B variant "field the Engine can diff"): keep a verdict in `Eligibility` next to `firstSeen`: `Verdict = managed | minimized | settlingExpired(failing) | notRegularApp | isKoko | notAXWindow(role) | notStandardSubrole(subrole) | noWindowID | notLayerZero(layer) | tooSmall | positionNotSettable`, stored as `private(set) var verdicts: [Sighting: Verdict]`. The Engine diffs `before.eligibility.verdicts` against after and logs only a change (a new sighting or a changed verdict), never each observation. `isManaged` stays a Bool wrapper. Logger Engine: category `events`, `.notice` for the first `managed` and for a first refusal, `.debug` for repeats: `window pid <pid> wid <id> eligibility <verdict>` and `window pid <pid> wid <id> managed`. Role, subrole and layer values are system constants and public; bundle id private; do not log the frame (private), only `tooSmall`.
- Day file: yes for the first `managed` and first refusal per window. Volume: a few per new window, bursts at launch (hundreds on a busy desktop); repeats must stay `.debug`.

#### core-settings-runtime-hotkeys-12 | AppRule.swift:60-71, 73-79 | `renumbered`
- Silent today: when a workspace's number goes to nil (renumber leaves a workspace unnumbered) the rules for it are dropped (`compactMap`, line 68-70) and the profile preferences too. The same function is used by the reducer (`WorkspaceState+Reorder.swift:49`) and by the Engine for settings (`Engine+Settings.swift:225-235`). The Engine line says `renumberWorkspace <id> to <n>` and nothing about the rules.
- Bug not diagnosable today: "My Chrome rule stopped working after I reordered workspaces." The rule was deleted from the settings when its workspace lost its number. The file was rewritten without it, and nothing marks when.
- Proposed line: pure helper `AppRule.renumbered(...)` returns `(kept, dropped)` or the Engine diffs `before.appRules` against after. Logger Engine, `.notice`: `appRules renumbered <old>→<new>: kept <k> dropped <d>`. The dropped rule's workspace number is public, the bundle id private. For the reducer's own copy: field `appRules N→M` appended to the Engine's `processed` text when the count changes.
- Day file: yes. Volume: rare (per renumber or reorder).

#### core-settings-runtime-hotkeys-13 | ParkingGeometry.swift:24-44, 56-75 | `corner(for:among:)` and `parkPoint`
- Silent today: the corner is chosen among four by what other displays reach, and the last line `?? .bottomRight` is a fallback when every corner is reached (43). The corner and the park point are computed inside the reducer (`WorkspaceState+Switch.swift:381-387`). The Engine line shows only that a `park` effect exists; the effect holds the point, but the corner is not named and the fallback is invisible. The Zoom exception (59, offset 0) is also silent.
- Bug not diagnosable today: "a parked window is still visible on the left monitor". The cause is the corner choice: with three displays in an L shape every corner is reached and bottomRight is chosen anyway. Nobody can tell this from a log, only by redoing the geometry from `displays`.
- Proposed line (logger Engine / EffectDispatcher, which can call the same pure `ParkingGeometry.corner` again with the state's displays): `.info` on every park, `.notice` on the fallback: `park window <key> display <displayKey> corner <bottomRight|...> fallback <bool> zoomException <bool>`. Add `ParkingCorner: String` raw values for public text. The point itself stays private (it is a frame). Better: `corner(for:among:)` returns `(corner, isFallback)`.
- Day file: yes for the fallback; per-park `.info` only if the lead keeps `.info` in files. Volume: per park, a burst of N windows on every switch.

#### core-settings-runtime-hotkeys-14 | UserSettings+Templates.swift:22-55, 9-16, TemplateNameRefusal.swift | template operation refusals
- Silent today: `saveTemplate`, `renameTemplate`, `overwriteTemplate` return a bare `Bool` that collapses blank name, taken name, no zones, name not found, and (for rename and overwrite) a built-in template. Engine callers `guard ... else { return }` (Engine+Templates.swift:60, 89, 107) and the CLI path discards the result with `_ =` (29, 31). Nothing logs a refusal.
- Bug not diagnosable today: "Save as template does nothing". The prompt stays open when the name is taken (the field shows it), but with no zones on the build display, or with a rename of a name that no longer exists, nothing happens and nothing is logged.
- Proposed line: return an outcome enum (`added | renamed | overwritten | refusedBlank | refusedTaken | noZones | notFound`). Logger Engine+Templates, category `events`, `.notice`: `template <save|rename|overwrite> refused <blank|taken|noZones|notFound>`. The name is private.
- Day file: yes. Volume: rare (user action).

### P2

#### core-settings-runtime-hotkeys-15 | UserSettings+Templates.swift:22-55 | template success
- Silent today: a saved, renamed or overwritten template has no line (Engine+Templates has no logger); settings write success has no line either.
- Proposed line (logger Engine+Templates): `.notice` `template <saved|renamed|overwritten> zones <z> accordions <a> total <n>`; name private. Day file yes. Volume: rare.

#### core-settings-runtime-hotkeys-16 | AppRule.swift:43-58 | `rules(setting:to:switch:)`
- Silent today: add, change in place, remove, and remove of an app that has no rule (`removeAll` no-op) all return a list. The Engine's `appRulesChanged rules N` (EventLogLine.swift) shows only the count. A change of `switch` only (same count) is invisible. The number is "not checked" here (comment, line 42-44): `Engine.setAppRule` guards it and returns silently at Engine+Settings.swift:56.
- Bug not diagnosable today: "I removed a rule and it is still there" (the remove was a no-op because of a bundle id typo) or "my rule moved to the wrong number".
- Proposed line: pure `AppRule.diff(old, new)` returns `(added, changed, removed)`. Engine `.notice` `appRulesChanged rules <n> added <a> changed <c> removed <r>` appended to the existing line, with the private part holding bundle id, number and switch flag. A rejected number (Engine+Settings.swift:56): `.notice` `setAppRule refused: number <n> outside 1-9`.
- Day file: yes. Volume: rare.

#### core-settings-runtime-hotkeys-17 | HotkeyRow.swift:66-97, HotkeyRecording.swift | `recording`
- Silent today: each key press on a recording row ends as `.accepted`, `.refused(String)` or `.cancelled`. The UI shows the string and nothing is logged (SettingsWindowView.swift:218-222). The refusal is a free string, so nothing structured can be logged. A nil `keys` gives "That key cannot be a hotkey." with no hint which key code.
- Bug not diagnosable today: "I cannot set ⌃⌥⌘1 for New workspace" (it is bound twice, refused with the holder named in the UI only) or "my recorded hotkey is not saved".
- Proposed line: give `.refused` a reason enum (`unrecordableKey | unbindableKey | noModifier | commandOnly | boundTwice(holder: HotkeyRow)`) with `message` and `logText`. Logger: Engine (new `engine.noteHotkeyRecording(row, result)` called from SettingsWindowView), category `hotkeys`, `.notice`: `hotkey recording row <switchFamily|...> <accepted keys <⌃⌥⌘1>|refused <reason> keys <..> holder <row>|cancelled>`. Key combinations are public (non-sensitive keys, SW-28). For an unrecordable key add the key code, public.
- Day file: yes. Volume: rare (user action).

#### core-settings-runtime-hotkeys-18 | HotkeySettings.swift:119-132, LiveSettingsFile.swift:74-83, Engine+Settings.swift:42-46 | `problem`
- Silent today: `problem` returns only the first problem, in table order, and not which rows are involved. `setHotkeys` returns silently when the problem is non-nil (Engine+Settings:43). The registration failure (CarbonHotkeyRegistry:57) logs a key code with no name and no event. `HotkeyService.register` drops a binding silently when `Hotkey(binding.keys)` is nil (HotkeyService.swift:139-140).
- Bug not diagnosable today: "⌃⌥⌘1 is bound twice" at launch: which two rows? A hotkey that does not work: the OSStatus is logged with a code, not which binding it was.
- Proposed line: `Problem` carries the `HotkeyRow`s (or a `rows: [HotkeyRow]` helper). Logs `.error` `hotkeys unusable: boundTwice <⌃⌥⌘1> rows <switchFamily,sendFamily>`; Engine.setHotkeys `.notice` `setHotkeys refused: <reason>`; HotkeyService `.notice` `hotkeys registered <n> refused <k> [<keys.name> event <kind>]` and `.error` per failure with `keys.name`, `event` kind, status. Add `HotkeyBinding.logText` (`⌃⌥⌘1 switchToNumber 1`).
- Day file: yes. Volume: rare (at launch, on trust change, on settings change).

#### core-settings-runtime-hotkeys-19 | HotkeySettings+Codable.swift:12-39, KeyCombination+Codable.swift:11-19, KeyCombination+Modifiers+Codable.swift:10-20, UserSettings+Codable.swift:32-34 | one bad entry resets all hotkeys
- Silent today (partly logged): any throwing entry (unknown modifier name, key of 0 or 2+ characters including `"ß".uppercased() == "SS"`, missing `modifiers`, wrong type) makes the whole `hotkeys` object the defaults. The 12 good entries are lost from koko's memory (the file keeps them until a save, see gap 10). The existing line prints the DecodingError but not that 12 other hotkeys were also reset.
- Proposed line: extend the existing log (LiveSettingsFile:63) to `.error` `hotkeys unreadable at <path>: <reason>; all 13 entries reset to defaults`. Day file yes. Volume: rare.

#### core-settings-runtime-hotkeys-20 | WaitingPlaceSettings.swift:43-64, 78-81 | clamp in `init`, `logText`
- Silent today: `init` replaces an invalid value with the default (second layer, after the decoder), and `logText` prints only `waitingPlaceSeconds` and `provisionalPlaceSeconds`. `frameTolerance` and the three restore burst values are not in the `setWaitingPlaceSettings` line. The e2e oracle does not parse that line (grep of `e2e/src`), so extending its tail is cheap.
- Bug not diagnosable today: after a reboot a window did not return to its place. You cannot see which burst length, gap and start limit, or which frame tolerance, the session ran with.
- Proposed line: `logText` = all six values: `waitingPlaceSeconds 600 provisionalPlaceSeconds 30 fillFrameTolerance 8 restoreBurstSeconds 60 restoreBurstGapSeconds 10 restoreBurstStartSeconds 180`. Engine `events` line, `.notice`, once at launch. Public (numbers). Volume: once per launch.

#### core-settings-runtime-hotkeys-21 | UserSettings.swift:131-144, LiveSettingsFile.swift:46-52 | first-launch defaults import
- Silent today: with no settings.json, the focus border colour, width and inset are copied from the defaults keys, with fallbacks (absent colour gives the default colour, invalid gives none or default width). A new file is written. No line says that settings.json was created, from which values, or what was rejected.
- Proposed line (logger LiveSettingsFile.load): `.notice` `settings.json created from defaults keys borderColor <#RRGGBB|none> width <w> barTopInset <i> rejected [..]`. Colour and numbers are public. Day file yes. Volume: once per install.

#### core-settings-runtime-hotkeys-22 | RuntimeStateChange.swift:19-49 | `runtimeStateChange(to:)`
- Silent today: three outcomes decide whether state.json is written now, debounced or not at all, and `persistedPart` lists what is excluded (drag, eligibility, focus, desktop click, accordion padding, waiting settings, `pointerFollowsDisplay`, place clock, bursts, first sightings). A field added later to `WorkspaceState` and not here would be persisted; a field excluded wrongly would be lost on a crash. The Engine's line shows neither the classification nor the write.
- Bug not diagnosable today: "state.json is stale after a crash" (the last change was classed `.none`) or "state.json is rewritten every observation" (a churning field is in the persisted part).
- Proposed line (logger Engine.persist and startWrite): `.debug` per event `persist change <none|titlesOnly|other> snapshotOnly <bool>` (per event: only emit when not `.none` at `.info`, `.none` at `.debug`); `.info` `runtime state written bytes <n> reason <other|titles|quit> intent <uuid8>` on success. Optional (P3 within): `changedParts([String])` that names the top-level groups that differ (windows, workspaces, desk, displays, bars) for the line. Day file: write success yes, classification no. Volume: per handled event for the classification, up to several per second during activity.

#### core-settings-runtime-hotkeys-23 | UserSettings.swift:113-129 | `withDefaultHotkeys`, `withDefaultAppearance`
- Silent today: "Restore Default Hotkeys" and "Restore Defaults" replace values without a line (Engine+Settings.swift:244-256). The previous value is lost.
- Proposed line (logger Engine): `.notice` `settings restoreDefaultHotkeys` and `settings restoreDefaultAppearance width <old>→<new> padding <old>→<new>`. Public numbers. Volume: rare.

#### core-settings-runtime-hotkeys-24 | VariantMirror.swift:14-17 | `init(_ state:)` trap
- Silent today: `Dictionary(uniqueKeysWithValues:)` over the workspaces' numbers traps if two workspaces share a number. The reducer should prevent it, but a trap here would run on every state write and every settings save, leaving no line (persistence.md L6: a reducer trap leaves no line for its event).
- Proposed line: use `uniquingKeysWith: { first, _ in first }` and let the Engine's invariant check log `.fault` `duplicate workspace number <n>` (id values public). Not a log in the core, a guard that makes the failure visible. Volume: never in normal use.

### P3

#### core-settings-runtime-hotkeys-25 | Eligibility.swift:47-53 | `forgetWindows`
- Silent today: decisions about gone windows are dropped. No count.
- Proposed line (Engine, using the verdict diff of gap 11): `.debug` `eligibility forgot <n> sightings, managed <m>`. Day file no. Volume: every observation with a change.

#### core-settings-runtime-hotkeys-26 | AccessibilityTrust.swift:3-9, SetupWindowModel.swift:14-19 | trust and setup projection
- Silent today: `untrusted` versus `revoked` and which sections show are decided in the projection and not logged (the trust grant has a line in category `trust`).
- Proposed line (setup window controller): `.info` `setup window sections [accessibility,nativeTiling] trust <untrusted|revoked|trusted> nativeTiling <bool>`. Give both enums raw strings. Volume: on trust or tiling change.

#### core-settings-runtime-hotkeys-27 | SettingsCodec.swift:47-57, RuntimeStateCodec.swift:83-93 | migration lifecycle
- Silent today: when `version < current` the migrations run and no line says from which version to which (today `SettingsCodec.migrations` is empty and all runtime ones throw, so it is dormant). `decodeReportingHotkeys` does not return the version read either.
- Proposed line (Engine / LiveSettingsFile): `.notice` `settings migrated schemaVersion <from>→<to>` and `.info` `settings loaded schemaVersion <v>`. Return the version read in the decode result. Volume: rare.

## 4. Cross-cutting notes for the lead

- **A. Decode notes without breaking purity.** Put a small reference-type collector in `JSONDecoder.userInfo` (a `CodingUserInfoKey`). Every lenient site (`try?`, `?? default`, `compactMap`/`filter` drops) appends `(path, reason, fallback)` to it. `SettingsCodec.decodeReportingHotkeys` returns the notes with the settings (it already returns two reasons through a re-decode; this generalises it). Only `LiveSettingsFile.load` logs. KokoCore stays free of `os`. One helper covers gaps 01-04, 19, 21. `RuntimeStateCodec.decode` can use the same collector for `WorkspaceState`.
- **B. A decision journal for the reducer.** One transient field on `WorkspaceState` (for example `journal: [Decision]`), cleared at the start of `handle` and read by the Engine after it, is the simplest way to surface "why" from decisions that today leave only an effect count. It must be reset in `RuntimeStateChange.persistedPart` and stay out of the persisted JSON. Gaps 05, 11, 12 and 13 would write to it. `Decision` should be an enum with a `logText` property made of ids and numbers only. Without this, each reason needs its own field.
- **C. Errors need a public reason.** `NSError.code` of a Swift enum error is a case index. Both file loaders log `<Type> <code>` publicly and the full text privately, so `SettingsError.unsupportedSchemaVersion(7)` and `(2)` are the same line. A `logReason` property (case name, version number, and for `DecodingError` the coding path without values) on `SettingsError`, `RuntimeStateError` and `DecodingError` fixes gaps 06, 07, 08 at once. Coding-path keys and indices are non-sensitive under SW-28; values are not.
- **D. Give enums raw string values for logs.** `ParkingCorner`, `HotkeyRow`, `AccessibilityTrust`, `TemplateNameRefusal`, `HotkeyRecording` reasons and `KeyCombination.name` (already non-sensitive) become the public text for gaps 13, 14, 17, 18, 26. Add `HotkeyBinding.logText`.
- **E. Make Bool-returning refusals return a reason.** `saveTemplate`, `renameTemplate`, `overwriteTemplate`, `AppRule.rules` and `HotkeySettings.problem` discard why. An outcome enum costs little and the Engine already has the sites that need it.
- **F. The settings and runtime-state sinks are all bare Loggers** in categories `settings`, `runtime-state` and `variant-recovery`, so none of the lines above reaches the day file today. Gaps 01-10 assume the lead routes those categories through `EventLog` (persistence.md D1).
- **G. Settings writes lose hand edits silently** (gaps 03, 10, 19): the read side drops entries and the write side rewrites the file without them. A line at both sides is worth more than any single field fallback. Consider a `.bad` copy before the first rewrite that would drop entries.
- **H. What the e2e oracle needs.** It parses `events` lines. Gaps 11, 12, 14, 16, 20 add new `events` text or extend a tail; extend lines at the end and keep the existing prefixes byte-identical. `setWaitingPlaceSettings` is not parsed by e2e/src (checked by grep).
- **I. Eligibility volume.** The verdict must be logged on change only. A refused window is re-decided on every observation for 5 s and then forever, so a per-observation line would flood.
