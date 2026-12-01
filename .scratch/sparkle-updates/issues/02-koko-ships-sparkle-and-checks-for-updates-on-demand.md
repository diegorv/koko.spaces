# 02: koko.spaces ships Sparkle and checks for updates on demand

**What to build:** The status menu gains **Check for Updates…**. Clicking it brings koko to the front and opens Sparkle's standard update window, with koko's name and icon. Until Issue 03 publishes the feed, that window reports that the feed could not be read. Under it:
- Sparkle 2.10.1 (exact pin) is embedded in the app bundle: only the app target links it, the XPC services are removed (both paths), the app has an rpath to its Frameworks folder, and CFBundleVersion carries the computed version.
- The nested code is signed inside-out with the hardened runtime in CI, and with the local identity in install.sh, so nightlies still notarize and pass Gatekeeper.
- The updater starts at launch with automatic daily checks and no first-run prompt. It accepts the `nightly` channel; Issue 04 makes that a setting. It declares gentle scheduled reminders.
- The Bundle Info.plist carries the feed URL, the public key from Issue 01 and the signed-feed keys.

Same change:
- the ADR recording Sparkle as the first dependency;
- Sparkle's license in the third-party notices;
- Dependabot watching the Swift package;
- the README, dependabot, security and privacy comments that claim no dependencies or no network calls.

See the spec's Implementation Decisions: Framework and version, ADR, Bundle and signing, App.

**Blocked by:** 01

**Status:** ready-for-agent

- [ ] Sparkle 2.10.1 is an exact SwiftPM pin used only by the app target; Package.resolved is committed; `koko` (the CLI) does not link it
- [ ] The built app has Sparkle.framework in Contents/Frameworks with symlinks intact and no XPC services, and the app executable has an rpath to it
- [ ] CFBundleVersion equals CFBundleShortVersionString (major.minor.commit-count)
- [ ] CI signs Autoupdate, Updater.app, the framework, `koko`, then the app, with the hardened runtime and a timestamp and without `--deep`; `codesign --verify --strict`, notarization and `spctl` pass on a nightly
- [ ] install.sh signs the same nested code, and a local install launches and loads Sparkle
- [ ] The Bundle Info.plist has SUFeedURL (the `appcast` release asset URL), SUPublicEDKey (from Issue 01), SUEnableAutomaticChecks, SURequireSignedFeed and SUVerifyUpdateBeforeExtraction; the feed URL appears in no Swift source
- [ ] The status menu model lists Check for Updates… right after Settings… and before the Debug submenu and Quit, covered by status menu model tests with and without the Debug submenu
- [ ] Choosing it activates koko and starts a user-initiated check; Sparkle's window comes to the front
- [ ] The updater's allowed channels include `nightly`; the user-driver delegate declares gentle scheduled reminders, and Swift 6 compiles cleanly (API claims checked against the 2.10.1 tag)
- [ ] The new ADR amends the "zero dependencies" rationale under SW-8 and the MVP 01 open question, and notes ADR-0001's "one process"
- [ ] THIRD_PARTY_NOTICES.md has a Sparkle section with its license; Dependabot covers the Swift package; the README and workflow comments name Sparkle and its daily feed request
- [ ] The AppVersion doc comment and the menu-bar-and-login spec line no longer give "1" as the CFBundleVersion example
- [ ] `swift build`, `swift test` and lint pass

## Comments
