# 04 discovery: no private text logged public, and one failure helper

No spec.md for this feature: the Issue holds the evidence, and report.md section 4.2 and row P1-41 give the background. Lines are at a21ede88, whose `Sources/` match 62443f28. Prior art for a stable code is `AccessibilityError.swift:15-24` (b78e571e).

## Files that change

- New `Sources/KokoPlatform/EventLogFile/ErrorLogText.swift`: `package struct ErrorLogText` with `publicPart`, `privatePart` and `init(_ error: any Error)`. The public part is `<Type> <domain> <code>`, plus ` errno <e>` when the NSError domain is `NSPOSIXErrorDomain` or its `NSUnderlyingErrorKey` error's is. The private part is `String(describing: error)`. A `SettingsWritePreparationFailure` is reported as its `cause`.
- `Sources/KokoCore/Settings/SettingsError.swift:1-7` and `Sources/KokoCore/RuntimeState/RuntimeStateError.swift:1-8`: `import Foundation` and `extension …: CustomNSError`, with `errorCode` 1 for `unsupportedSchemaVersion` and 2 for `notAnObject`.
- `Sources/KokoPlatform/Settings/LiveSettingsFile.swift:6-8`: `SettingsWritePreparationFailure`, its `cause` and a `package init(cause:)` become `package`, because the tests import KokoPlatform without `@testable`. At `:62-69` both decode lines print the helper's parts, and the comment at :62 is deleted. `log` at `:169-176` goes through the helper.
- `Sources/KokoPlatform/Engine/Engine+RuntimeState.swift:136-144` (`log`): goes through the helper.
- `Sources/KokoPlatform/Engine/Engine+VariantRecovery.swift:37-40` (`reportMirrorProblem`): logs `<action> (error <public part>)` with the description private. Its callers stay as they are: `Engine+Settings.swift:308-310` and `Engine+VariantRecovery.swift:70, 109`.
- `Sources/KokoPlatform/Engine/EffectDispatcher.swift:275-289`: the `effect not carried out` line takes the helper's parts, and `summary` with the bundle id stays public. At `:233` the point becomes `.private`.
- `Sources/KokoPlatform/Engine/Engine+Termination.swift:33-34`: the combination and the profile become `.private`.
- `Sources/KokoPlatform/CommandSocket/LiveCommandSocketServer.swift:65, 147`: the path becomes `.private`. `:71` and `:320` use the helper.
- `Sources/KokoPlatform/EventLogFile/EventLogFile.swift:108`: uses the helper (see Risks).
- `Sources/KokoPlatform/LoginItem/LaunchAtLogin.swift:54-56` and `Sources/KokoPlatform/Setup/TCCAccessibilityEntryResetter.swift:21`: the helper replaces `localizedDescription` (see Defaults).
- Not changed: `LiveHUD.swift:52-53` (D11) and `failureSummary` at `EffectDispatcher.swift:333-343` (D5).

## Plan

1. Red: add `Tests/KokoCoreTests/SettingsErrorTests.swift` and `RuntimeStateErrorTests.swift`, each suite named after its file. Each has one `@Test` per case and asserts that `(error as NSError).code` is 1 or 2. `unsupportedSchemaVersion` is checked with two versions. These fail today because the codes are case indexes.
2. Red: add `Tests/KokoPlatformTests/ErrorLogTextTests.swift`, suite `ErrorLogTextTests`. It asserts `publicPart` exactly, with the domain read from `(error as NSError).domain` rather than hard-coded, and checks which part holds the error's text:
   - `a file error's path is in the private part only`: `CocoaError(.fileReadNoPermission)` with `NSFilePathErrorKey` and an underlying `POSIXError(.EACCES)` gives `CocoaError <domain> 257 errno 13`;
   - `a POSIX error shows its errno`: `POSIXError(.ENOSPC)`;
   - `a decoding error's value at fault is in the private part only`: a `.dataCorrupted` that names a typed modifier;
   - `koko's settings and runtime-state errors show their fixed codes`: arguments covering every case;
   - `a settings write preparation failure reports its cause`;
   - `an Accessibility error shows its AXError code`: `.failed(code: AXError.invalidUIElement.rawValue)`, as `AccessibilityErrorTests` does;
   - `a cancellation shows its type`.
3. Green: add the two `CustomNSError` extensions, then `ErrorLogText`, then make `SettingsWritePreparationFailure` `package`.
4. Change the sites above, the four hand-written formatters first. Drop the SW-28 comments that now repeat the helper's doc: `EffectDispatcher.swift:275-277`, `LiveSettingsFile.swift:169`, `Engine+RuntimeState.swift:136-137`.
5. Check: run `scripts/test-file.sh` on the three new files and on `EffectFailureSummaryTests`, `AccessibilityErrorTests` and `LiveSettingsFileTests`, then the typecheck. Criterion 1 is checked by reading: `grep -n 'privacy: .public'` over the changed files must show no path, name, `error` or description.

## Prior-art tests

- `Tests/KokoPlatformTests/AccessibilityErrorTests.swift:7-17`: an error's bridged code, with arguments.
- `Tests/KokoPlatformTests/EffectFailureSummaryTests.swift:10-23`: exact log text from arguments.

## Defaults taken

- D5 (b): the bundle id stays public in `effect not carried out`. The SW-28 exception text belongs to Issue 20.
- D11 (b): the quit line's names become private and get no index, since the profile index is P1-25 in Issue 12. The HUD's `announce on <screen>` stays public.
- `LaunchAtLogin.swift:54-56` and `TCCAccessibilityEntryResetter.swift:21` join this Issue: Issue 05 routes both into the day file and assumes no error text is public by then.
- `SettingsWritePreparationFailure` gets no code of its own: the helper reports its `cause`, the second option in criterion 3.
- Codes start at 1, so both tests fail first. From memory: today `unsupportedSchemaVersion`, the payload case, is index 0. `errorDomain` keeps its default, as `AccessibilityError`'s does.
- errno is read at most one level deep: the error itself, then its `NSUnderlyingErrorKey`.
- The private part is `String(describing: error)`, which is what `\(error, privacy: .private)` prints today.
- `stage <s>` and the `<action> failed:` wording of P1-41, and the keys-only decode text of P1-36, belong to Issue 14. `Engine+Settings.swift:307-316` stays as it is.
- The helper's two parts match `EventLog.log(_:private:)` (`EventLog.swift:22-24`), so Issue 05 can pass them straight through.

## Risks

- Lines move before this runs. Issue 01 adds the settings outcome to `LiveSettingsFile.load` (`:43-86`). Issue 02 rewrites the catch at `EventLogFile.swift:107-109` for its gap line: keep its line, and give only the unified-log text to the helper, if that text is still there. Issue 03 changes the server's default `EventLog` (`LiveCommandSocketServer.swift:50`). `slow-app-moves` Issue 01 may edit the dispatcher's failure path. Re-check each of these.
- From memory, not checked: `String(describing:)` of a `CocoaError` prints its userInfo, path included, and `DecodingError` bridges to `NSCocoaErrorDomain`.
- No test can check criterion 1, because a `Logger` call cannot be read back.
