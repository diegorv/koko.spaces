# 01: The owner creates the update signing key

**What to build:** Sparkle needs one EdDSA key pair for the project before any build can ship the updater. The owner generates it on their Mac with Sparkle's `generate_keys` (from the Sparkle 2.10.1 release archive), so the private key lives in the login keychain. They export it with `generate_keys -x` and store it as the repo secret `SPARKLE_ED_PRIVATE_KEY`, and they keep a backup of the exported file outside the repo. The public key is posted in this Issue's Comments, so Issue 02 can put it in the app's Info.plist. See the spec, Further Notes: "Owner steps before the first agent build".

**Blocked by:** None (can start immediately)

**Status:** ready-for-human

- [ ] An EdDSA key pair exists in the owner's login keychain
- [ ] The repo secret `SPARKLE_ED_PRIVATE_KEY` holds the exported private key (one line, base64)
- [ ] A backup of the exported private key is kept outside the repo
- [ ] The public key (the `SUPublicEDKey` value) is posted in Comments below
- [ ] Nothing private is committed

## Comments
