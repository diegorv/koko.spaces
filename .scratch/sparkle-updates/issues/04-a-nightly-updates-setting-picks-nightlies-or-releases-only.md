# 04: A Nightly updates setting picks nightlies or tagged releases only

**What to build:** The Settings window's General page gains a **Nightly updates** toggle, with a one-line note that off means only tagged releases. It is on by default. On, the updater is offered every nightly. Off, it is offered only builds on the default channel (release.yml), and the current build is kept until a release with a higher build number exists. A toggle takes effect at the next check without a relaunch. The value is a flat settings.json key; a missing key reads as on. The mapping from the setting to Sparkle's allowed channels is a pure function in KokoCore.

See the spec's Implementation Decisions: App (allowed channels, Settings).

**Blocked by:** 02, 03

Issue 03 creates the update hand check this Issue extends.

**Status:** ready-for-agent

- [ ] UserSettings has Nightly updates, default on; a settings.json without the key decodes to on, an explicit false round-trips, and a wrong type falls back to on (codec tests)
- [ ] An Engine setter writes only that field (Engine settings tests)
- [ ] The Settings window model's General page lists the toggle with its title and note (Settings window model tests), and the view shows it
- [ ] A KokoCore function maps on to `["nightly"]` and off to an empty set (unit test); the updater delegate uses it with the Engine's current settings on every check
- [ ] The update hand check in docs/manual-checks.md gains a step: with Nightly updates off, a nightly-only newer version is not offered
- [ ] `swift build`, `swift test` and lint pass

## Comments
