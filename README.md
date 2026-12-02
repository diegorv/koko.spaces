<div align="center">

<img src="docs/assets/icon.png" alt="koko.spaces app icon" width="128" height="128" />

# koko.spaces

**Named workspaces and drag-to-snap zones for macOS.**
<br />
A menu-bar app that groups your windows by task, switches between them with one key, and needs no config file.

[![Nightly][nightly-badge]][nightly-url]
[![Platform][platform-badge]][platform-url]
[![License][license-badge]][license-url]
[![Main][ci-badge]][ci-url]
[![Built with Claude Code][claude-badge]][claude-url]

[**Download**](#-download) &nbsp;·&nbsp;
[**Hotkeys**](#-hotkeys) &nbsp;·&nbsp;
[**Spec**](docs/spec/README.md) &nbsp;·&nbsp;
[**Glossary**](GLOSSARY.md) &nbsp;·&nbsp;
[**CLI**](docs/spec/cli.md)

</div>

---

## Why koko.spaces

<table>
<tr>
<td width="33%" valign="top">

### 🖱 Built by dragging

Drag a window and the zones of its display appear; drop it and it fits. Pick a zone layout from the templates in build mode. Everything is in the menu and the Settings window, and every hotkey can be recorded there. No TOML to edit.

</td>
<td width="33%" valign="top">

### 🅿️ Parked, not minimized

Windows of a hidden workspace are moved just off-screen into a corner of their display, the trick AeroSpace uses. No native Spaces and no private SkyLight calls, so the next macOS update has less to break.

</td>
<td width="33%" valign="top">

### 🛟 Never strands a window

The whole desk is written to disk before any window moves. After a quit, a crash or a reboot, koko brings every window back. Show all (⌃⌥⌘0) is always one key away. koko makes no network calls.

</td>
</tr>
</table>

## ✨ Highlights

<table>
<tr>
<td width="33%" valign="top">
🗂 <a href="docs/spec/workspaces.md"><b>Workspaces</b></a><br />
<sub>Numbered 1 to 9, named, live: whatever you do in one is saved as you go. Membership is per window, not per app.</sub>
</td>
<td width="33%" valign="top">
🔀 <a href="docs/spec/switching-and-show-all.md"><b>Switching and show all</b></a><br />
<sub>⌃⌥⌘ and a digit, back to the previous one, and ⌘Tab or the Dock follow a parked window to its workspace.</sub>
</td>
<td width="33%" valign="top">
🧲 <a href="docs/spec/zones-drag-and-snap.md"><b>Zones, drag and snap</b></a><br />
<sub>Zones show while you drag, with no modifier. ⇧ drops a window freely; accordion zones offset the windows they stack.</sub>
</td>
</tr>
<tr>
<td width="33%" valign="top">
🧱 <a href="docs/spec/build-mode-and-templates.md"><b>Build mode and templates</b></a><br />
<sub>Halves, Thirds, 60 / 40, Quarters and your own templates. Variants keep several arrangements of one workspace.</sub>
</td>
<td width="33%" valign="top">
↔️ <a href="docs/spec/zone-resize.md"><b>Zone resize</b></a><br />
<sub>Resize a zoned window and the divider moves with it; the neighbouring windows follow when you let go.</sub>
</td>
<td width="33%" valign="top">
🖥 <a href="docs/spec/displays.md"><b>Multiple displays</b></a><br />
<sub>Each display shows its own workspace and switches on its own. Unplug and replug, and each display gets its workspace back.</sub>
</td>
</tr>
<tr>
<td width="33%" valign="top">
📌 <a href="docs/spec/windows-come-and-go.md"><b>App rules and seats</b></a><br />
<sub>A new window of an app joins the workspace you chose for it, and a seated app's window goes straight to its zone.</sub>
</td>
<td width="33%" valign="top">
⌨️ <a href="docs/spec/cli.md"><b>The <code>koko</code> command</b></a><br />
<sub>Read and change the desk from scripts or Raycast, with JSON replies, <code>--dry-run</code> and <code>--if-rev</code>. Ships with a Claude Code skill.</sub>
</td>
<td width="33%" valign="top">
📊 <a href="docs/spec/bar-bridge.md"><b>Bar bridge</b></a><br />
<sub>A snapshot file, a change notification and a <code>koko://switch</code> URL, so a bar like sketchybar can show and switch workspaces.</sub>
</td>
</tr>
<tr>
<td width="33%" valign="top">
🔲 <a href="docs/spec/focus-border.md"><b>Focus border</b></a><br />
<sub>An outline around the focused zoned window, with its colour and width set in Settings.</sub>
</td>
<td width="33%" valign="top">
🧹 <a href="docs/spec/parking-and-rescue.md"><b>Parking and rescue</b></a><br />
<sub>The parking corner avoids neighbouring displays, and stray off-screen windows are pulled back at launch and while koko runs.</sub>
</td>
<td width="33%" valign="top">
💾 <a href="docs/spec/persistence-and-recovery.md"><b>Persistence and recovery</b></a><br />
<sub>A runtime state file kept apart from <code>settings.json</code>, written before every move, read back after a crash.</sub>
</td>
</tr>
</table>

**[See every capability, with what is tested and what is not →](docs/spec/README.md)**

## ⌨ Hotkeys

The defaults. Every one can be changed in Settings > Hotkeys or in `settings.json`.

| Keys | What it does |
|---|---|
| ⌃⌥⌘ 1–9 | Switch the focused display to that workspace |
| ⌃⌥⌘⇧ 1–9 | Send the front window to that workspace |
| ⌃⌥⌘ F1–F9 | Put the front window in that zone |
| ⌃⌥⌘N | New workspace |
| ⌃⌥⌘M | Build mode on or off |
| ⌃⌥⌘0 | Show all windows; again to end it |
| ⌃⌥⌘B | Back to the previous workspace |
| ⌃⌥⌘C | Bring forward the next window stacked in the front window's zone |
| ⌃⌥⌘L | Next variant of the workspace |
| ⌃⌥⌘⇧→ / ⌃⌥⌘⇧← | Move the workspace to the next or previous display |
| ⌃⌥⌘→ / ⌃⌥⌘← | Give the workspace the next number up or down |

All of it is also in the menu bar, so no action needs a hotkey. The full table is in [Send and hotkeys](docs/spec/send-and-hotkeys.md).

## 📦 Download

There is no stable release yet. Grab the **`.dmg`** from the [latest Nightly](https://github.com/diegorv/koko.spaces/releases/latest): a build of `main`, signed with a Developer ID and notarized, for **Apple silicon** on **macOS 26 or later**. Each push to `main` that changes the app publishes a new one, so it may be broken or incomplete.

1. Open it and drag `koko.spaces.app` to `/Applications`.
2. Open it and grant **Accessibility** when the setup window asks. koko needs nothing else.
3. Turn off macOS's own window tiling if the setup window warns about it: it fights koko's zones.

### After installing from the `.dmg`

> [!IMPORTANT]
> The `.dmg` installs only the app. The `koko` command and the koko skill for Claude Code ship inside it, but nothing puts them where your shell and Claude Code look: [`scripts/install.sh`](#build-from-source) does that for a source build. After a `.dmg` install, link them once:
>
> ```sh
> mkdir -p ~/.local/bin ~/.claude/skills
> ln -sf /Applications/koko.spaces.app/Contents/MacOS/koko ~/.local/bin/koko
> ln -sfn /Applications/koko.spaces.app/Contents/Resources/skills/koko ~/.claude/skills/koko
> koko ping
> ```
>
> The links point at the app, not at a version, so they keep working when a newer Nightly replaces it. `~/.local/bin` has to be on your `PATH`. If Claude Code runs with `CLAUDE_CONFIG_DIR` set, link the skill into that folder's `skills` instead.

### Build from source

Needs macOS 26, Xcode with Swift 6.4, and a Developer ID Application or Apple Development certificate in the keychain. A stable signing identity keeps the Accessibility grant across rebuilds, so the script refuses to sign ad hoc. It prefers Developer ID: that signature matches the Nightly's, so a local build and a Nightly share one grant, where an Apple Development build makes macOS ask again each time you switch.

```sh
scripts/install.sh
```

It builds and signs the app, installs it in `/Applications`, relaunches it, links `koko` into `~/.local/bin` and the koko skill into `~/.claude/skills`. Set `KOKO_SIGN_IDENTITY` to pick a certificate.

> [!NOTE]
> **macOS only, built for one person.** koko.spaces is a personal project, made to replace AeroSpace on one Mac. Bug reports are welcome as issues.

### Version numbers

A build's version is `X.Y.Z`. `X.Y` is the major and minor in `CFBundleShortVersionString` of [`Bundle/Info.plist`](Bundle/Info.plist), and `Z` is the number of commits since the one that set that `X.Y`, counted by [`scripts/version.sh`](scripts/version.sh). Each Nightly is tagged `nightly-X.Y.Z`. The Settings window and `koko --version` add the commit the app was built from, as in `0.3.0-82cb8a5`.

To start a new major or minor, edit `X.Y` in the plist and commit: that commit builds `X.Y.0`, the next one `X.Y.1`. A new major works the same way, but the minor is whatever you write, so going from `0.3` to `1.0` means writing `1.0.0`. The script ignores the patch written in the plist.

The build number (`CFBundleVersion`) is the total commit count. Unlike the patch, it never restarts, because macOS wants the build number to grow across versions.

## 🚦 Quality gates

| Workflow | Status | What it checks |
|---|---|---|
| **Main** | [![Main][ci-badge]][ci-url] | On every push to `main` that is not docs only: `swift build`, `scripts/lint.sh` (swift-format and module fences) and `swift test`, the E2E harness's `bun test` and type check, and actionlint and shellcheck over the workflows and scripts. When the push changes the app, every one of them runs, and the Nightly is built only after they pass |
| **PR** | [![PR][pr-badge]][pr-url] | The same CI, plus Security and Privacy, on every pull request |
| **Secret Scan** | [![Secret Scan][secrets-badge]][secrets-url] | gitleaks on every push to `main` and every PR, docs included |
| **Commit policy** | [![Commit policy][commit-policy-badge]][commit-policy-url] | Flags a `fix:` commit that changes app code without a test or a `Test-Exempt:` trailer |
| **Security** | [![Security][security-badge]][security-url] | `bun audit` of the E2E harness, and a daily full-history gitleaks scan |
| **Privacy** | [![Privacy][privacy-badge]][privacy-url] | Fails on any networking API in the shipped code: koko talks to nothing but its own local socket |
| **Dependabot** | [![Dependabot][dependabot-badge]][dependabot-url] | Update PRs for the GitHub Actions and the E2E harness. `Package.swift` has no dependencies |
| **Nightly** | [![Nightly][nightly-badge]][nightly-url] | Signed, notarized builds of `main`, published by **Main** once CI passed. The badge shows the latest one |
| **Release** | [![Release][release-badge]][release-url] | Signed, notarized builds of `X.Y.Z` tags on `main` |

The checks only a person can run on the real Mac (unplugging a display, the lid, a reboot, the Accessibility grant) are listed in [Manual checks](docs/manual-checks.md).

## 🛠 Built with

<p>
<img alt="Swift 6" src="https://img.shields.io/badge/Swift_6-F05138?style=for-the-badge&logo=swift&logoColor=white" />
<img alt="SwiftUI" src="https://img.shields.io/badge/SwiftUI-0D96F6?style=for-the-badge&logo=swift&logoColor=white" />
<img alt="AppKit" src="https://img.shields.io/badge/AppKit-000000?style=for-the-badge&logo=apple&logoColor=white" />
<img alt="macOS 26" src="https://img.shields.io/badge/macOS_26-000000?style=for-the-badge&logo=apple&logoColor=white" />
<img alt="Bun" src="https://img.shields.io/badge/Bun-000000?style=for-the-badge&logo=bun&logoColor=white" />
</p>

A native Swift package with no dependencies, in Swift 6 language mode with strict concurrency. `KokoCore` holds the workspace state as a pure, unit-tested reducer with no AppKit inside; `KokoPlatform` talks to Accessibility, CoreGraphics and the event tap; `KokoSpaces` is the menu-bar app and `KokoCLI` the `koko` command. Why it is built this way is in the [ADRs](docs/adr/).

koko.spaces is written with [Claude Code](https://docs.anthropic.com/en/docs/claude-code), with human review.

## 📚 Learn more

- 📖 **[As-built spec](docs/spec/README.md)**: what each capability does today, with evidence for every behavior
- 🔤 **[Glossary](GLOSSARY.md)**: the words used in the code, specs and tests
- 🧭 **[Architecture decisions](docs/adr/)**: why native Swift, why parking instead of Spaces, why a pure reducer
- ✅ **[Manual checks](docs/manual-checks.md)**: the steps only a person on the real Mac can run
- 🤖 **[koko skill](skills/koko/SKILL.md)**: how an agent drives koko with the `koko` command

## 🙏 Credits

[AeroSpace](https://github.com/nikitabobko/AeroSpace) showed the way with off-screen parking and per-window identity. Zone geometry, the zone overlay, the event tap and the Accessibility wrapper are adapted from [Plonk](https://github.com/ostapondo/Plonk) under the MIT license; [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) lists every copied file.

## 📄 License

Licensed under the [MIT License](LICENSE).

<!-- Badge reference definitions -->

[ci-badge]: https://img.shields.io/github/actions/workflow/status/diegorv/koko.spaces/main.yml?branch=main&label=Main&logo=github&logoColor=white
[ci-url]: https://github.com/diegorv/koko.spaces/actions/workflows/main.yml
[pr-badge]: https://img.shields.io/github/actions/workflow/status/diegorv/koko.spaces/pr.yml?label=PR&logo=github&logoColor=white
[pr-url]: https://github.com/diegorv/koko.spaces/actions/workflows/pr.yml
[secrets-badge]: https://img.shields.io/github/actions/workflow/status/diegorv/koko.spaces/secrets.yml?branch=main&label=Secret%20Scan&logo=github&logoColor=white
[secrets-url]: https://github.com/diegorv/koko.spaces/actions/workflows/secrets.yml
[commit-policy-badge]: https://img.shields.io/github/actions/workflow/status/diegorv/koko.spaces/commit-policy.yml?branch=main&label=Commit%20policy&logo=github&logoColor=white
[commit-policy-url]: https://github.com/diegorv/koko.spaces/actions/workflows/commit-policy.yml
[security-badge]: https://img.shields.io/github/actions/workflow/status/diegorv/koko.spaces/security.yml?label=Security&logo=github&logoColor=white
[security-url]: https://github.com/diegorv/koko.spaces/actions/workflows/security.yml
[privacy-badge]: https://img.shields.io/github/actions/workflow/status/diegorv/koko.spaces/privacy.yml?label=Privacy&logo=github&logoColor=white
[privacy-url]: https://github.com/diegorv/koko.spaces/actions/workflows/privacy.yml
[dependabot-badge]: https://img.shields.io/github/actions/workflow/status/diegorv/koko.spaces/dependabot/dependabot-updates?label=Dependabot&logo=dependabot&logoColor=white
[dependabot-url]: https://github.com/diegorv/koko.spaces/actions/workflows/dependabot/dependabot-updates
[nightly-badge]: https://img.shields.io/github/v/release/diegorv/koko.spaces?display_name=tag&label=Nightly&logo=github&logoColor=white
[nightly-url]: https://github.com/diegorv/koko.spaces/releases/latest
[release-badge]: https://img.shields.io/github/actions/workflow/status/diegorv/koko.spaces/release.yml?event=push&label=Release&logo=github&logoColor=white
[release-url]: https://github.com/diegorv/koko.spaces/actions/workflows/release.yml
[license-badge]: https://img.shields.io/badge/license-MIT-blue
[license-url]: ./LICENSE
[platform-badge]: https://img.shields.io/badge/platform-macOS%2026%2B-lightgrey?logo=apple&logoColor=white
[platform-url]: https://github.com/diegorv/koko.spaces#-download
[claude-badge]: https://img.shields.io/badge/built%20with-Claude%20Code-D97757?logo=anthropic&logoColor=white
[claude-url]: https://docs.anthropic.com/en/docs/claude-code
