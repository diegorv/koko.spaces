# 03: Every nightly and release lands in a signed appcast, and koko updates itself

**Status:** ready-for-agent
**Blocked by:** 01, 02

**What to build:** After a nightly or a tagged release is published, the appcast on the fixed `appcast` release lists it. Nightlies are on the `nightly` channel and releases on the default channel. The feed is signed, so an installed koko from Issue 02 is offered the newer build and can Install and Relaunch.

A reusable **appcast sync** workflow reconciles the feed with the 10 newest nightly and 10 newest X.Y.Z releases. It takes no inputs. nightly.yml and release.yml call it after publishing, and it can be run by hand. All callers share one concurrency group: a pending sync GitHub drops is healed by the next.

Each missing item uses the metadata of the app in that release's checksum-verified `.dmg`. [`scripts/bundle.sh`](../../../scripts/bundle.sh) writes the total commit count to `CFBundleVersion`. [`scripts/version.sh`](../../../scripts/version.sh) computes the display version, whose patch restarts at zero when the major or minor changes.

For each missing item:
- the `.dmg` hash is checked against the release's checksums and the `.dmg` is EdDSA-signed;
- the notes are the "What's Changed" commit list as Markdown;
- minimum macOS is 26.0.0;
- the release item sorts before a nightly with the same numeric build number.

The feed is signed, checked for well-formed XML, and verified against the shipped SUPublicEDKey (not the private key), together with every `.dmg` signature. It is uploaded only when something changed. The `appcast` release is created on first use as a pre-release that is never Latest. Only this job sees `SPARKLE_ED_PRIVATE_KEY`; the Apple secrets never do.

See "Appcast and CI" in the [Sparkle spec's implementation decisions](../spec.md#implementation-decisions).

- [ ] A reusable appcast sync workflow exists, runs on the macOS runner with Sparkle's tools from the pinned 2.10.1 archive (SHA-256 checked), and is called by nightly.yml and release.yml after their release is published, plus workflow_dispatch
- [ ] Callers share one concurrency group that never cancels a running sync; callers forward only `SPARKLE_ED_PRIVATE_KEY` and grant `contents: write`
- [ ] The `appcast` release is created when missing, as a pre-release that never takes Latest; the README badge and `releases/latest` still point at the newest nightly
- [ ] Each item's `sparkle:version` matches the shipped app's numeric `CFBundleVersion`. Its `sparkle:shortVersionString` matches `CFBundleShortVersionString` and the `X.Y.Z` part of the tag.
- [ ] Each item has the `nightly` channel for nightlies only, minimum system version 26.0.0, the release's publish date, a link to the release page, the commit list as Markdown description, and an enclosure with the `.dmg` URL, length, type and EdDSA signature
- [ ] The feed keeps the wanted set (the 10 newest tags per channel, by version) and sorts it by numeric `sparkle:version`, highest first, including across a display-version patch reset. For equal build numbers, the default-channel release precedes the nightly.
- [ ] The feed and every `.dmg` signature are verified against the SUPublicEDKey in the Bundle Info.plist before upload; a wrong secret fails the job
- [ ] A second sync with no new release uploads nothing
- [ ] Any sync failure fails the calling workflow; the new workflow is in main.yml's app paths filter; release.yml's secret list names `SPARKLE_ED_PRIVATE_KEY`
- [ ] actionlint and shellcheck pass
- [ ] A new entry in [the manual checks](../../../docs/manual-checks.md), in the existing format: install an older Developer ID nightly by hand, run Check for Updates…, Install and Relaunch, then confirm one koko running, the new version in the Settings window footer, the Accessibility grant intact, parked windows restored and `koko` commands working
- [ ] After merge this Issue stays ready-for-human until the owner records that hand check in Comments

## Comments
