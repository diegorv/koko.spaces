# 04 discovery: recover a runtime file with duplicate workspace numbers

At `4c3bf683480d41c25b445d5cd9ddebd6da56ea2e`, a schema-6 file containing two different workspace IDs with number 1 passes `RuntimeStateCodec.decode`. The next trusted launch constructs a dictionary keyed by number and hits a Swift precondition. The file remains in place for the next launch. Both reviews independently traced that path. The origin and frequency of such damaged files remain unknown. [Source evidence](evidence.md) · [Validation design](validation.md)

The glossary assigns each numbered workspace its own digit. Multiple workspaces may have no number. ADR-0005 provides a recovery policy for an unreadable runtime file. Classify duplicate ownership as a decoding error and reuse the existing fresh-launch path. [Glossary](../../../../GLOSSARY.md) · [ADR-0005](../../../../docs/adr/0005-runtime-state-written-before-effects.md)

## Files that change

- `Sources/KokoCore/RuntimeState/RuntimeStateCodec.swift:75` — in `decode(_:migrations:)`, validate the decoded workspace array after applying migrations and before returning it. Insert each non-nil number into a local `Set<Int>` and throw on the first repeated insertion.
- `Sources/KokoCore/RuntimeState/RuntimeStateError.swift:2` — add the equatable case `duplicateWorkspaceNumber(Int)`. The argument identifies the conflicting value.
- `Tests/KokoCoreTests/RuntimeStateCodecTests.swift:12` — reuse its two-workspace fixture for the bad input and the unnumbered and uniquely numbered controls.
- `Tests/KokoPlatformTests/EngineRuntimeStateTests.swift:45` — exercise the trusted launch with the existing `FakeRuntimeStateFile`, fake window system and injected settings.
- `Tests/KokoCoreTests/KokoCommandTests.swift:157` — extend offline state fallback coverage to ambiguous numbers.
- `docs/spec/persistence-and-recovery.md:127` — add the new semantic rejection alongside the existing unreadable-file behavior and reference the new tests.

## Plan (test first, one commit each)

1. **Reject duplicates during decode.** Encode the two-workspace fixture, change only the second object's serialized number from 2 to 1, then decode. Require `RuntimeStateError.duplicateWorkspaceNumber(1)`. This test should first fail because the current decoder returns a value. Testing the codec directly avoids a fatal precondition inside the test process. Add the error case and the uniqueness check. Retain the exact original 1/2 round trip. In a second fixture remove the numbers from both objects and assert that both workspace IDs survive with nil numbers. Check the existing migration and valid number-exchange controls. Finish when malformed ownership is rejected and all three valid cases decode or relaunch successfully.
2. **Verify recovery through the Engine.** Supply the bad bytes to `FakeRuntimeStateFile(contents:)`. Run the same trusted launch fixture against an empty file as a control, with identical fake observations and a recognizable variant for workspace 1 in `UserSettings`. Require matching fresh workspaces, the expected variant, and identical visible window memberships. Check that `badContents` equals the original bytes exactly and that the new contents decode. Launch again using that file. Verify that the recovered workspace IDs survive and the stored bad bytes still equal the input. The existing production catch in `Engine+RuntimeState.swift:16` calls `setAside()` on a decode error. The missing-state branch in `Engine+VariantRecovery.swift:49` supplies the settings variants. These paths should satisfy the regression once step 1 lands.
3. **Verify the CLI and document the disposition.** Inject the bad bytes into the existing offline `koko state` command test. Require a nonzero status, the existing “cannot decode” error containing the path, and no successful desk output. The fallback calls the shared codec before building its projection at `Sources/KokoCore/ReadModel/KokoCommand.swift:176`. Record the new reason for setting a runtime file aside in the persistence spec. During implementation, run the focused Swift suites `RuntimeStateCodecTests`, `EngineRuntimeStateTests`, `VariantMirrorRecoveryTests` and `KokoCommandTests`.

## Defaults taken

- Apply the validation after structural decoding. The wire format stays schema 6 and retains its existing migration rules.
- A conflict makes both numbered owners ambiguous. Silently choosing one could transfer definitions between them or drop a set of variants. Preserve the entire input via the established bad-file mechanism.
- Preserve the existing separation of responsibilities. The Engine owns the bad-file move. The CLI exposes a read-only error. The valid-state mirror continues to handle legal number exchanges and offline edits.
- This work has no correctness dependency on another audit ticket. Coordinate changes to `RuntimeStateCodec.swift` if issue 05 also adds a persistence migration.
- The implemented `build-01` scenario covers startup with no runtime file on a real desk. Only the codec and fake-Engine regressions exercise the damaged bytes. Future owner sign-off uses the normal scenario without injecting damage into an installed app.

## Risks / not done

- This discovery used source inspection. No user incident, fixture execution or real-Mac reproduction was established.
- Byte preservation requires `setAside()` to succeed. The live adapter replaces the previous `state.json.bad` and the Engine logs a move failure under its existing policy. Filesystem failure handling and keeping several bad-file generations are outside this issue.
- This repair addresses duplicate non-nil numbers. Checking every invariant of a live desk at decode would change which historical states the app accepts. Other malformed fields need separate evidence and acceptance criteria.
