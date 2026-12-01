# 04. Recover from duplicate workspace numbers in state.json

**Status:** ready-for-agent

**Blocked by:** none

Priority: P2 (medium). Requires a damaged file and can prevent each subsequent trusted launch.

## Problem

At `4c3bf683480d41c25b445d5cd9ddebd6da56ea2e`, two workspaces with distinct IDs and the same non-nil number pass `RuntimeStateCodec.decode`. During startup, `prepareVariantLaunch` constructs the variant mirror. Its dictionary requires unique workspace numbers and terminates the process before the Engine can set the damaged file aside. Ordinary renumbering exchanges owners and has no known path to producing this file.

## Expected behavior

Reject the ambiguous state before returning it to the Engine or offline CLI. On a writable runtime directory, the Engine preserves the input byte-for-byte in `state.json.bad` and starts with the same workspaces and settings variants as a fresh launch. Unnumbered workspaces can coexist.

## Files

Change the runtime codec and error enum under `Sources/KokoCore/RuntimeState/`, the core codec and CLI tests, the platform Engine runtime tests, and the persistence spec. The discovery lists the symbols, fixtures and ownership of the recovery operation. [Discovery](../work/04/discovery.md) · [Evidence](../work/04/evidence.md) · [Independent validation](../work/04/validation.md)

## Acceptance criteria

- [ ] A current-schema fixture with distinct workspace IDs and duplicated number 1 throws `RuntimeStateError.duplicateWorkspaceNumber(1)` at decode. Two nil numbers survive decoding, and distinct numbers and a legal number exchange retain their previous behavior.
- [ ] A trusted Engine using the corrupted fake file reaches the same fresh desk as a missing-file control with identical observations and settings. It keeps the original bad bytes, writes a decodable state, and can relaunch from that replacement.
- [ ] The offline CLI returns a nonzero decode error naming the path. It uses its read-only path.
- [ ] The persistence spec records the rejected input and its recovery behavior. The corrupt-input regression uses synthetic bytes. The fresh-launch scenario below covers the resulting desk only.

E2E: quick, build-01

## Comments

- 2026-11-30, discovery completed by source inspection at `4c3bf683`. Implementation, test execution and owner sign-off are pending.
