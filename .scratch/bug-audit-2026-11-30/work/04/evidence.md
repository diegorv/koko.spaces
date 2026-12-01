# 04 evidence: duplicate workspace numbers at launch

Source inspected at `4c3bf683480d41c25b445d5cd9ddebd6da56ea2e`. An otherwise decodable schema-6 file with two distinct workspaces whose `number` is 1 reaches a Swift dictionary precondition during launch. The code path establishes the failure for this input. No incident report or evidence that normal workspace operations write this input was found in the reviewed paths. This investigation used source inspection only.

## Trigger and contract

A minimal fixture starts with the existing two-workspace state in `Tests/KokoCoreTests/RuntimeStateCodecTests.swift:12`. Keep each workspace ID, variants, desk and configuration. Change only the second workspace's serialized `number` from 2 to 1. This is a repeated value in an array of separate objects. It does not rely on a duplicate JSON object key or the JSON parser's treatment of repeated keys.

`GLOSSARY.md:13` specifies allocation of the lowest available digit, or no number after the ninth. The normal creation path uses a set of occupied numbers (`Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:150`), and renumbering exchanges with the previous owner (`Sources/KokoCore/Workspace/WorkspaceState+Reorder.swift:41`). Two unnumbered workspaces are valid. `docs/adr/0005-runtime-state-written-before-effects.md` requires setting aside unreadable state and starting fresh. Losing variant ownership by choosing either conflicting workspace would be an additional product decision.

## Path through the source

1. `Sources/KokoPlatform/Engine/Engine+Launch.swift:23` awaits variant preparation before queueing the launched event. A settings writer can also request preparation before launch at `Sources/KokoPlatform/Engine/Engine+Settings.swift:269`.
2. `Sources/KokoPlatform/Engine/Engine+RuntimeState.swift:16` reads and decodes the bytes. Its catch moves the original to the bad-file location and returns nil for a thrown error. `Sources/KokoPlatform/RuntimeState/LiveRuntimeStateFile.swift:33` performs the move.
3. `Sources/KokoCore/RuntimeState/RuntimeStateCodec.swift:75` checks schema and migration eligibility, then decodes the state at line 94. `Sources/KokoCore/Workspace/WorkspaceState.swift:202` decodes an array of workspaces. Neither operation checks whether two decoded numbers are equal. Optional mirror metadata is read separately at `Sources/KokoPlatform/Engine/Engine+RuntimeState.swift:160`.
4. On success `Sources/KokoPlatform/Engine/Engine+VariantRecovery.swift:52` builds a mirror. `Sources/KokoCore/RuntimeState/VariantMirror.swift:15` passes every non-nil number and its owner to `Dictionary(uniqueKeysWithValues:)`. Both pairs have key 1. This initializer traps. The call precedes receipt comparison, reconciliation and archive creation. The engine never reaches the launch event. A subsequent trusted launch reading the same bytes reaches the same precondition.
5. If decoding rejects the duplicate, `Sources/KokoPlatform/Engine/Engine+VariantRecovery.swift:49` already maps the nil result to a fresh launch using the variant definitions from settings. The existing archive for competing *valid* mirror edits is a separate path. Its accepted policy is recorded in `.scratch/archived/audit-hardening/issues/09-decide-variant-mirror-reconciliation.md`.

## Existing defenses, counterexamples and coverage

- `Sources/KokoCore/Workspace/WorkspaceState+Invariants.swift:107` checks for repeated numbers. `Tests/KokoCoreTests/InvariantTests.swift:286` exercises this diagnostic on in-memory state. The decode and preparation paths above never call this diagnostic.
- Malformed JSON, a newer schema and unsupported historical schemas already have decoding and fresh-launch cases. See `Tests/KokoCoreTests/RuntimeStateCodecTests.swift:270`, `:586` and `Tests/KokoPlatformTests/EngineRuntimeStateTests.swift:107`. The latter asserts exact bad-file bytes and compares the recovered state with a first launch. Its inputs cannot reach the mirror constructor.
- A clean-shutdown flag, a different boot session or a valid mirror receipt does not bypass the constructor. Multiple nil numbers drop out in the constructor's `compactMap` and must continue to decode. An ordinary number exchange leaves distinct owners and remains valid even when settings contain an independent edit.
- The offline CLI also decodes this file via `Sources/KokoCore/ReadModel/KokoCommand.swift:176`. Rejecting the input at the codec boundary gives it its existing read-only decode-error path. Bad-file quarantine belongs to the engine.

## Fix boundary

Validate uniqueness of non-nil workspace numbers after migration and structural decoding, before returning a `WorkspaceState` from `RuntimeStateCodec.decode`. Throw a specific error (for example a new case in `Sources/KokoCore/RuntimeState/RuntimeStateError.swift`) whose value identifies the repeated number. Keep the on-disk schema and the normal workspace allocator unchanged. The engine already knows how to handle the thrown error.

A locally deduplicated owner dictionary would allow ambiguous workspace numbers to propagate. The subsequent `variantDefinitions` projection assigns by number at `Sources/KokoCore/Workspace/WorkspaceState+VariantDefinitions.swift:15`, so one workspace's definitions would replace the other's. Broad rejection based on the entire live invariant suite would also change the treatment of unrelated persisted states. Range validation, arbitrary semantic corruption, recovery from a failed filesystem move and salvage of damaged entries are separate concerns.

The remaining empirical question is whether anyone has encountered duplicate numbers in production. A codec regression can establish the failure without reaching a precondition. After implementing that check, the existing fake-file engine seam can establish that the original bytes are preserved and a usable replacement state is written.
