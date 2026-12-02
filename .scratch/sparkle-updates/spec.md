# Sparkle updates

Status: ready-for-agent

## Problem Statement

koko.spaces ships as a signed, notarized nightly `.dmg` on GitHub Releases, often several times a day, and release.yml can publish a tagged release the same way. The installed app does not know any of this. To get a fix, the owner has to notice that a new nightly exists, open the releases page, download the `.dmg`, quit koko, drag the app over the old one and open it again. In practice the installed copy falls behind `main`. A bug fixed hours ago is still on the desk, and a hand check (`docs/manual-checks.md`) may run against an old build without anyone noticing.

## Solution

koko.spaces checks GitHub for a newer build once a day, using Sparkle 2, the usual update framework for macOS apps outside the App Store. When a newer build exists, Sparkle's standard window shows the version and its commit list, with Skip, Remind Later and Install and Relaunch. Install downloads the same `.dmg` the release page offers, checks its EdDSA signature and its Developer ID signature, quits koko the normal way (the command socket stops, parked windows are restored), replaces the app in `/Applications` and opens the new one. The Accessibility grant survives because the signature identity does not change.

The status menu gains **Check for Updates…** for checking on demand. The Settings window's General page gains a **Nightly updates** toggle. It is on by default, which offers every nightly. Turned off, koko is offered only builds published by release.yml.

Both workflows feed one appcast, `appcast.xml`, kept as the only asset of a permanent GitHub release tagged `appcast`. That release is never marked Latest. Nightly items carry the Sparkle channel `nightly`; release items are on the default channel. CI signs every `.dmg` and the feed itself with an EdDSA key kept in a GitHub secret.

## User Stories

1. As the owner, I want koko.spaces to check for a newer build on its own, so that the installed copy does not fall behind `main`.
2. As the owner, I want the check to happen at most once a day, so that a day with many nightlies does not interrupt me many times.
3. As the owner, I want automatic checks on from the first launch without a permission prompt, so that a fresh install does not ask a question I always answer the same way.
4. As the owner, I want an update window that shows the new version and what changed, so that I can decide whether to install now.
5. As the owner, I want the changes shown as the commit list the nightly release already carries, so that the update window and the release page tell the same story.
6. As the owner, I want Install and Relaunch to replace the app in `/Applications` and reopen it, so that I never drag a `.dmg` again.
7. As the owner, I want Remind Later, so that an update can wait until I finish what I am doing.
8. As the owner, I want Skip This Version, so that I can pass over a nightly I know is broken.
9. As the owner, I want the option to let Sparkle install updates automatically, offered in its window, so that I can choose to never be asked.
10. As the owner, I want automatic install to stay off unless I opt in, so that the desk never restarts under me without my consent.
11. As the owner, I want a **Check for Updates…** item in the status menu, so that I can fetch a fix right after its nightly is published.
12. As the owner, I want Check for Updates… to bring its window to the front even though koko has no Dock icon, so that the result does not open behind other windows.
13. As the owner, I want Check for Updates… to say plainly when I am already up to date, so that I know the check ran.
14. As the owner, I want a scheduled update alert found while I work to open behind my windows, so that a background check does not break my flow. (Sparkle may bring it to the front right after koko launches, at login for example.)
15. As the owner, I want a **Nightly updates** toggle in the Settings window's General page, so that I can choose between every nightly and only tagged releases.
16. As the owner, I want Nightly updates on by default, so that updates work today, while nightlies are the only builds published.
17. As the owner, I want turning Nightly updates off to keep my current build until a tagged release with a higher build number exists, so that I am never offered a downgrade. A nightly that automatic install already downloaded before I turned it off may still install at the next quit.
18. As the owner, I want the Nightly updates setting stored in settings.json like my other settings, so that it survives relaunches and updates.
19. As the owner, I want a settings.json without the new key to read as Nightly updates on, so that existing installs keep getting updates.
20. As the owner, I want the update to quit koko through its normal quit path, so that parked windows come back before the app is replaced.
21. As the owner, I want the relaunched koko to start normally and not be blocked by the single-instance check, so that I am never left with no koko after an update.
22. As the owner, I want the Accessibility grant to survive an update between Developer ID builds, so that I do not have to re-grant it after every nightly. A local build signed with Apple Development that updates to a nightly changes certificate: Sparkle allows it because the EdDSA signature is valid, and macOS asks for the grant again once.
23. As the owner, I want the `koko` command-line tool and the koko skill links to keep working after an update, so that scripts and Claude Code still find them.
24. As the owner, I want an update to be refused if the `.dmg` was not signed with the project's EdDSA key, so that a tampered download is never installed.
25. As the owner, I want the feed itself to be signed, so that someone who can overwrite the appcast asset cannot show fake notes or point me at another download.
26. As the owner, I want an update to be refused if the new app's Developer ID signature does not match, so that only builds from this project replace koko.
27. As the owner, I want the Settings window footer to keep showing the version and commit I am running, so that I can confirm an update happened.
28. As the owner, I want the update window to use koko's name and icon and never mention Sparkle, so that it looks like part of the app.
29. As the owner, I want koko not to send system profile data with update checks, so that the only data that leaves the Mac is the feed request itself.
30. As the owner, I want the README to say exactly what network traffic koko makes, so that the privacy claim stays true.
31. As a maintainer, I want every nightly to add itself to the appcast on the `nightly` channel, so that nightly users are offered it as soon as it is published.
32. As a maintainer, I want every tagged release to add itself to the appcast on the default channel, so that users with Nightly updates off are offered it.
33. As a maintainer, I want the appcast to stay at one fixed URL, so that the URL built into every installed app never has to change.
34. As a maintainer, I want the `appcast` release never to become Latest, so that the README badge and `releases/latest` keep pointing at the newest build.
35. As a maintainer, I want nightly and release publishing to never write the appcast at the same time, and a publish that GitHub cancels while it waits to be picked up by the next one, so that no published build goes missing from the feed.
36. As a maintainer, I want a rerun of an already published nightly or release to leave the appcast unchanged, so that reruns are safe.
37. As a maintainer, I want nightlies that finish out of push order to still leave the newest items per channel in the feed, so that pruning never drops the highest build.
38. As a maintainer, I want the appcast to keep only the most recent items per channel, so that the feed stays small however many nightlies ship.
39. As a maintainer, I want the first publish to create the `appcast` release when it does not exist, so that no manual setup is needed beyond the key.
40. As a maintainer, I want the EdDSA private key to live only in a GitHub secret and only in the job that signs the feed, so that it never shares a job with the Apple signing secrets.
41. As a maintainer, I want CI to verify the feed's and each `.dmg`'s signature against the public key the app ships, before uploading, so that a broken feed or a wrong secret is never published.
42. As a maintainer, I want CI to fail loudly if the appcast step fails, so that I notice when users stop getting updates.
43. As a maintainer, I want the feed to compare updates by the app's build number and show its short version, so that a new minor release is offered even when its patch resets to zero.
44. As a maintainer, I want Sparkle pinned to an exact stable version, so that a beta or a surprise upgrade never reaches the updater.
45. As a maintainer, I want Dependabot to watch the Swift package, so that Sparkle security fixes reach koko.
46. As a maintainer, I want the bundled Sparkle.framework without its XPC services, so that a non-sandboxed app does not carry code it never uses.
47. As a maintainer, I want Sparkle's nested code signed inside-out with the hardened runtime, so that notarization and Gatekeeper accept the app.
48. As a maintainer, I want install.sh to sign the framework too, so that local builds load Sparkle and keep the same designated requirement.
49. As a maintainer, I want the `koko` command-line tool not to link Sparkle, so that the CLI stays small and network-free.
50. As a maintainer, I want Sparkle's license in the third-party notices, so that redistributing its binary meets its license.
51. As a maintainer, I want an ADR recording that Sparkle is the first dependency and why, so that the "zero dependencies" default is changed on purpose rather than by drift.
52. As a maintainer, I want a hand check for a real update from an older nightly, so that the relaunch, the Accessibility grant and the CLI links are verified on a real Mac.

## Implementation Decisions

**Framework and version**
- Sparkle 2 by SwiftPM, pinned to exactly 2.10.1, the latest stable on 2026-12-01. 2.11 is in beta, and its feed bundle identifier check (SURequireFeedBundleIdentifier) is not used until it is stable.
- Only the KokoSpaces app target depends on Sparkle. KokoCore stays free of it, and so does KokoCLI. Package.resolved is committed.
- Dependabot gains the Swift ecosystem. The comments in dependabot.yml, security.yml and privacy.yml, and the README's "no dependencies" and "no network calls" lines, are updated to name Sparkle and its daily feed request.

**ADR**
- A new ADR records Sparkle as the first third-party dependency. It amends the "zero dependencies is the default" rationale under SW-8 in the Swift rules and the MVP 01 open question "No third-party dependencies", for this one case. It also records that Sparkle's helper processes (Autoupdate, Updater.app) run only during an install. _This loosens the "one process" consequence of ADR-0001 further; the `koko` CLI is already a second executable. It is worth it because the alternative, a hand-written updater that verifies signatures and swaps the bundle, is a security-critical second codebase._

**Bundle and signing**
- The app bundle gets `Contents/Frameworks/Sparkle.framework`, copied with symlinks and permissions preserved. The KokoSpaces executable gets an rpath to `@executable_path/../Frameworks`. A plain `swift build` gives only `@loader_path`.
- The framework's XPC services are removed, both the versioned `XPCServices` directory and the top-level `XPCServices` symlink, so no dangling link is left. The app is not sandboxed and never enables them.
- Keep the two version fields the bundle already ships. For `CFBundleShortVersionString`, the major and minor come from the plist and the patch counts commits since that major and minor were set. The commit that sets a new minor has patch zero. `CFBundleVersion` is the total commit count at the same revision and keeps increasing along main across that reset. See [version calculation](../../scripts/version.sh) and [bundle assembly](../../scripts/bundle.sh).
- Signing order, each with the hardened runtime and a secure timestamp in CI: Autoupdate, Updater.app, Sparkle.framework, the `koko` tool, the app. `--deep` is never used. install.sh signs the same nested code with its local identity.
- Bundle Info.plist gains:
  - `SUFeedURL` = `https://github.com/diegorv/koko.spaces/releases/download/appcast/appcast.xml`
  - `SUPublicEDKey` = the project's public EdDSA key
  - `SUEnableAutomaticChecks` = YES
  - `SURequireSignedFeed` = YES
  - `SUVerifyUpdateBeforeExtraction` = YES
- Left at Sparkle's defaults: `SUScheduledCheckInterval` (one day), `SUAutomaticallyUpdate` (NO), `SUAllowsAutomaticUpdates` (the option is offered), `SUEnableSystemProfiling` (NO), `SUSignedFeedFailureExpirationInterval` (20 days). The last one means that after 20 days of feed signature failures Sparkle offers updates anyway, without notes or links: the failsafe for a lost key.
- The feed URL lives only in Info.plist, never in a Swift string, so the privacy scan of Sources stays meaningful.

**App**
- The composition root creates one long-lived Sparkle standard updater controller, started at launch, with an updater delegate and a user-driver delegate owned by the app target.
- The updater delegate's allowed channels are `["nightly"]` when Nightly updates is on and empty when it is off. Sparkle asks on every check, so a toggle takes effect at the next check without a relaunch.
- The user-driver delegate declares support for gentle scheduled update reminders, which a dockless app needs to avoid Sparkle's warning. It leaves showing the alert to Sparkle's standard window; there is no custom reminder UI. The updater delegate protocol is main-actor already. The user-driver delegate protocol carries no actor annotation, so under Swift 6 its conformance may need a nonisolated or `@preconcurrency` declaration. Check this against the 2.10.1 headers: this spec read 2.11-beta code.
- Check for Updates… activates the app before asking the updater to check. Sparkle 2.10.1 does not activate a dockless app for a check started from the menu bar; 2.11 does.
- Status menu model: a new item, **Check for Updates…**, whose action the app handles itself, like Settings and Quit. Its place is directly after Settings… and before the Debug submenu and Quit. It is always enabled; a second click while a check is open brings Sparkle's window forward.
- Settings: a new boolean, Nightly updates, defaulting to on. It is a flat settings.json key; a missing key reads as on (SW-35). It has a settings field and an Engine setter that writes only that field. The Settings window model's General page shows it as a toggle titled "Nightly updates", with a one-line note saying that off means only tagged releases.
- Quit: no change. Sparkle's installer sends the normal quit Apple Event. `applicationShouldTerminate` already stops the command socket, answers `terminateLater`, lets the Engine restore parked windows and write its state, and replies within the 3 s termination timeout, never cancelling. The installer waits for the process to exit before it replaces and relaunches the app, so the new copy should not meet the single-instance check. The hand check confirms this.
- The Settings footer already shows the short version and commit from the bundle. If the commit is missing, it shows the build number alongside the short version. bundle.sh always writes the commit, so the fallback appears only in bundles it did not make. [AppVersion](../../Sources/KokoCore/SettingsWindow/AppVersion.swift).

**Appcast and CI**
- A permanent release tagged `appcast` holds one asset, `appcast.xml`. It is a pre-release created with Latest off, so it never takes `releases/latest`. It is created on first use when missing.
- One reusable workflow, **appcast sync**, reconciles the feed with the releases. It takes no inputs and does not care which build triggered it. nightly.yml calls it after its release is published, and so does release.yml; it can also be run by hand (workflow_dispatch).
- Concurrency: it runs under one group shared by every caller, never cancelling a running sync. GitHub keeps only the newest pending run in a group (nightly.yml already relies on this), so a pending sync can be dropped. That is harmless by design: the next sync adds every release the feed lacks.
- Secrets: it is the only job that sees the EdDSA secret, `SPARKLE_ED_PRIVATE_KEY`, read from stdin by `sign_update --ed-key-file -`. The Apple secrets are never in this job. The calling jobs forward the secret explicitly and grant `contents: write`.
- Runner and tools: it runs on the macOS runner, because Sparkle's tools are macOS binaries. It takes them from the pinned Sparkle release archive, checked against a pinned SHA-256.
- Steps:
  1. List the releases. The wanted set is the 10 newest `nightly-*` releases (channel `nightly`) and the 10 newest `X.Y.Z` releases (default channel), by tagged version.
  2. Download the current `appcast.xml`, or start an empty feed when the `appcast` release does not exist yet.
  3. For each wanted release with no item for its tagged version and channel:
     1. Download its `.dmg` and `checksums-sha256.txt` and check the hash.
     2. Run `sign_update` on the `.dmg` to get `sparkle:edSignature` and `length`.
     3. Add an item with:
        - `sparkle:version` from the packaged `CFBundleVersion` (numeric build number)
        - `sparkle:shortVersionString` from the packaged `CFBundleShortVersionString` (display version)
        - `sparkle:channel`, for nightlies only
        - `sparkle:minimumSystemVersion` 26.0.0
        - `pubDate` (the release's publish date)
        - a `link` to the release page
        - `<description sparkle:format="markdown">` holding only the "What's Changed" commit list from the release body (`gh release view`); the install and checksum sections are left out
        - an enclosure with the release's `.dmg` download URL, length, `application/octet-stream` type and EdDSA signature
  4. Drop items outside the wanted set. Sort by numeric `sparkle:version`, highest first. A tagged release comes before a nightly with the same build number.
  5. If nothing changed, stop without uploading: a rerun is a no-op.
  6. Sign the feed with `sign_update` and check that the XML is well-formed.
  7. Verify the feed signature and every `.dmg` signature against the `SUPublicEDKey` the app ships, read from the Bundle Info.plist, not against the private key. `sign_update --verify` derives the public key from the private key it is given, so it alone would pass with a wrong secret. A plain Ed25519 verify with that public key, such as with openssl, is enough.
  8. Upload the feed to the `appcast` release with `--clobber`.
- Any failure fails the calling workflow. Nightly and release publishing stay as they are: the `.dmg` and the release are already out when the sync runs.
- **One commit on both channels.** The tagged release and the nightly built from the same commit share both bundle values. The feed places the default-channel item first for older installations eligible for both. An installation already running that build gets its next offer when an eligible channel publishes a higher build number. Skip This Version applies to both items. [Release workflow](../../.github/workflows/release.yml) and [nightly workflow](../../.github/workflows/nightly.yml).
- The appcast logic is inline bash in that workflow (owner decision on 2026-12-01). It is checked by actionlint/shellcheck and by the steps above, with no unit test.
- release.yml's secrets list gains `SPARKLE_ED_PRIVATE_KEY`. main.yml's app paths filter includes the new workflow, so changing it runs a nightly.
- `THIRD_PARTY_NOTICES.md` gains a section for Sparkle as a redistributed binary with its license text, extending the file beyond copied code.

**Multi-display**
- No behavior in this spec depends on displays. The update window opens where Sparkle places it, which is untested with several monitors.

## Testing Decisions

- A good test checks behavior through an existing public seam: what a model or codec returns for a given input. It never checks which Sparkle API was called.
- **Status menu model** (KokoCore): Check for Updates… appears after Settings… and before Quit, with and without the Debug submenu, and its title matches. Prior art: the tail-order and title tests in StatusMenuModelTests.
- **UserSettings codec** (KokoCore): a settings.json without the key decodes to Nightly updates on; an explicit false round-trips; a wrong type falls back to the default. Prior art: the fallback tests in SettingsCodecTests and UserSettingsTests.
- **Engine settings** (KokoPlatform): setting Nightly updates writes only that field. Prior art: EngineSettingsTests and LiveSettingsFileTests.
- **Settings window model** (KokoCore): the General page lists the Nightly updates toggle with its title and note. Prior art: SettingsWindowModelTests.
- **Allowed channels:** the mapping from the setting to the channel set is a pure function of the setting value, placed where KokoCore tests can cover it: on gives `["nightly"]`, off gives an empty set.
- **Bundle, signing and appcast:** no unit tests (shell and CI). The checks are:
  - shellcheck and actionlint;
  - `codesign --verify --strict`, notarization and `spctl` on the built app, which already run in build-signed-app;
  - the feed and `.dmg` signatures verified against the shipped `SUPublicEDKey`, and XML well-formedness, before upload;
  - a second appcast sync run with no new release, which must upload nothing;
  - one real nightly whose `appcast.xml` is downloaded and inspected.
- **Hand check:** a new entry in `docs/manual-checks.md`, following the existing format, with the Accessibility grant check as its model:
  1. Install an older nightly. It must be a Developer ID build: a local Apple Development build re-asks for Accessibility once, by design.
  2. Run Check for Updates….
  3. Install and Relaunch.
  4. Confirm: one koko running, the new version in the footer, the Accessibility grant intact, the arrangement and parked windows restored, `koko` CLI commands working, and Nightly updates off hiding nightly-only versions.
- This spec has no `E2E:` line: nothing it adds moves windows on the desk.

## Out of Scope

- Delta updates. generate_appcast creates them only when every old archive sits in one folder.
- A custom update UI, custom gentle reminders, or an in-app update badge.
- Sandboxing the app or enabling Sparkle's XPC services.
- Sparkle 2.11 features (feed bundle identifier, NSStatusItem activation) until 2.11 is stable.
- Phased rollouts, critical updates, informational updates and minimum-autoupdate versions.
- Changing how nightly.yml and release.yml build, name, mark Latest or write release notes.
- Turning nightlies into pre-releases once a stable release exists. nightly.yml's comment already covers that.
- Updating the `koko` CLI or the koko skill outside the app bundle; they ship inside it and follow it.
- An update setting for check frequency or automatic install. Sparkle's own window offers automatic install.

## Further Notes

- **Owner steps before the first agent build (ready-for-human):** these become their own ready-for-human Issue, numbered first, and every Issue that builds or publishes is blocked by it.
  1. Run Sparkle's `generate_keys` on the owner's Mac. The private key stays in the login keychain.
  2. Export it with `-x` into the `SPARKLE_ED_PRIVATE_KEY` repo secret.
  3. Put the printed public key in the Bundle Info.plist as `SUPublicEDKey`.
  4. Back up the exported key. Losing it means rotating keys through a Developer ID-signed `.dmg` update, which `SUVerifyUpdateBeforeExtraction` allows only for dmg archives.
- **The first build with Sparkle cannot update itself into existence.** Every copy before it has no updater, so it is installed by hand once. From then on, updates flow.
- **Feed signing must be on from the first Sparkle build.** Turning `SURequireSignedFeed` on later would need a feed migration.
- **Legacy build numbers.** Before the version-script change, multiple releases shipped with `CFBundleVersion` set to `1`. If the first sync includes several of them in the same channel, their tagged versions identify separate items but their build numbers tie. Ordering within that tie is open.
- **Unverified so far:**
  - the path of Sparkle's tools inside SwiftPM's artifacts (the spec uses the release archive instead);
  - whether `swift build` with the binary target leaves anything else to copy;
  - whether the 2.10.1 Swift 6 conformance compiles without `@preconcurrency`;
  - whether GitHub's redirect from the release download URL to its object storage is followed for the feed and the enclosure. Sparkle uses a default URL session with no redirect delegate, so it should be.

  The first nightly confirms all four.
- **Not checked by the review:** whether gitleaks flags `SUPublicEDKey`, which is public and safe to commit, but may need an allowlist entry; and whether `gh release upload --clobber` leaves a short window where the feed returns 404. A failed check is retried the next day, so that window is harmless.
- **Sources:**
  - Sparkle repo at commit 86fd1c1 (2026-11-27). That commit is 2.11.0-beta.1 code, so the implementing agent re-checks every 2.10.1 API claim against the 2.10.1 tag;
  - Sparkle's documentation site repo (`sparkle-project.github.io`), pages documentation/index, publishing, customization, sandboxing and gentle-reminders;
  - Sparkle's GitHub releases list (2.10.1 Latest, 2.11.0-beta.1 pre-release).
