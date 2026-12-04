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
[![Quality Gate][sonar-gate-badge]][sonar-url]
[![Coverage][sonar-coverage-badge]][sonar-url]
[![Security Rating][sonar-security-badge]][sonar-url]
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

Drag a window to see the zones on its display, then drop it into one. Choose a layout in build mode and record your shortcuts in Settings > Hotkeys.

</td>
<td width="33%" valign="top">

### 🅿️ Parked, not minimized

Windows of a hidden workspace are moved just off-screen into a corner of their display, the trick AeroSpace uses. No native Spaces and no private SkyLight calls, so the next macOS update has less to break.

</td>
<td width="33%" valign="top">

### 🛟 Recover your workspace

koko reads the saved desk each time it starts. After a reboot, apps can reopen their windows in their saved places. By default, koko holds those places for ten minutes from its first successful window scan after it has Accessibility permission. Outside build mode, press ⌃⌥⌘0 to bring parked windows back into view.

</td>
</tr>
</table>

## ✨ Highlights

<table>
<tr>
<td width="33%" valign="top">
🗂 <a href="docs/spec/workspaces.md"><b>Workspaces</b></a><br />
<sub>Numbered 1 to 9, named, live: changes take effect as you make them, with no save step. Membership is per window, not per app.</sub>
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
<sub>Each display shows its own workspace. When you reconnect a monitor, koko applies any arrangement saved for that combination in the active profile. Otherwise the monitor gets back the workspace it showed, unless you switched or moved that workspace onto another display that still shows it.</sub>
</td>
</tr>
<tr>
<td width="33%" valign="top">
📌 <a href="docs/spec/windows-come-and-go.md"><b>App rules and seats</b></a><br />
<sub>App rules choose a workspace for new windows, and seats assign zones. A reopening window that fills a waiting place returns to its saved workspace and placement first.</sub>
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
<sub>Before moving windows, koko normally attempts to save the desk. If the write fails, koko logs the error and can still move the windows. On quit, koko tries to restore parked windows before attempting its final save. Revoking Accessibility permission can prevent those restores.</sub>
</td>
</tr>
</table>

**[See every capability, with what is tested and what is not →](docs/spec/README.md)**

## ⌨ Hotkeys

The defaults. Every one can be changed in Settings > Hotkeys or in `settings.json`.

| Keys | What it does |
|---|---|
| ⌃⌥⌘ 1–9 | Focus the display showing that workspace, or show it on its own display |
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

For a hidden workspace, the number hotkey tries its preferred display first, then the display where its last focused window is parked, then the main display. The menu bar also lets you switch, create and arrange workspaces, and show all windows. See [Send and hotkeys](docs/spec/send-and-hotkeys.md) for the full list.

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
| **PR** | [![PR][pr-badge]][pr-url] | CI on PRs to `main`, except changes confined to Markdown, `docs/`, `.scratch/` or `LICENSE`. Security and Privacy run when their respective [path filters](.github/workflows/pr.yml) match |
| **Secret Scan** | [![Secret Scan][secrets-badge]][secrets-url] | gitleaks on every push to `main` and every PR, docs included |
| **Commit policy** | [![Commit policy][commit-policy-badge]][commit-policy-url] | Flags a `fix:` commit that changes app code without a test or a `Test-Exempt:` trailer |
| **Security** | [![Security][security-badge]][security-url] | `bun audit` of the E2E harness, and a daily full-history gitleaks scan |
| **Sonar** | [![Quality Gate][sonar-gate-badge]][sonar-url] | SonarQube Cloud analysis with the coverage of the Swift tests, on pushes to `main` and PRs that are not docs only |
| **Privacy** | [![Privacy][privacy-badge]][privacy-url] | Fails on any networking API in the shipped code: koko talks to nothing but its own local socket |
| **Dependabot** | [![Dependabot][dependabot-badge]][dependabot-url] | Update PRs for the GitHub Actions and the E2E harness. `Package.swift` has no dependencies |
| **Nightly** | [![Nightly][nightly-badge]][nightly-url] | Signed, notarized builds of `main`, published by **Main** once CI passed. The badge shows the latest one |
| **Release** | [![Release][release-badge]][release-url] | Signed, notarized builds of `X.Y.Z` tags on `main` |

The checks only a person can run on the real Mac (unplugging a display, the lid, a reboot, the Accessibility grant) are listed in [Manual checks](docs/manual-checks.md).

## 🩺 Code health

[`scripts/health.sh`](scripts/health.sh) prints numbers about the code base, to compare from one MVP to the next and to plan refactoring. It reads the code and its git history, changes nothing in the sources, and fails on nothing. CI does not run it.

```sh
scripts/health.sh                                  # the default sections, in seconds
scripts/health.sh --coupling                       # also the folder dependencies and their graphs
scripts/health.sh --coverage --unused --coupling   # everything
```

| Section | When | What it shows | Needs |
|---|---|---|---|
| Size | always | Code, test and comment lines; the Engine's files and its coordination and observed vars; the reducer files; the cases of the event and effect enums | |
| Largest and most changed files | always | The biggest files, the files over 200 lines, and the files the most commits touched (each Issue lands as one commit) | |
| Function complexity | always | Functions over a cyclomatic complexity (CCN) of 10 | Lizard |
| Hotspots | always | Files ranked by commits × the total CCN of their functions: complex code that keeps changing | Lizard |
| Duplicated code | always | Per file, the lines in a copied block and the files that hold the other copies. A copy with renamed variables still counts | Lizard |
| Change together | always | Folders, and files in different folders, that change in the same commits, with the share of commits they have in common. Commits of more than 30 files are left out | |
| State writers and relay-lite runs | always | Which reducer files write each state field; time, tokens and review findings of each delivered Issue | |
| Line coverage | `--coverage` | Line coverage per module. Runs the tests, so it takes minutes | |
| Unused code | `--unused` | The code Periphery finds unused | Periphery |
| Folder dependencies | `--coupling` | From the compiler's index: the strongest references between folders, each folder's instability, the cycles between folders with their weakest edges, and the graphs | Graphviz, for the SVGs |

Install the optional tools with `brew install lizard-analyzer periphery graphviz`. A section whose tool is missing says so, and the others still run.

`--unused` and `--coupling` build an index store in `.build/periphery`: about two and a half minutes the first time, seconds after. `--coupling` also builds [`scripts/coupling`](scripts/coupling), a small tool on Apple's [indexstore-db](https://github.com/swiftlang/indexstore-db) that counts the references between files. It is a package of its own, so the app keeps no dependencies, and its first build downloads indexstore-db.

Reading the coupling report:

- **Instability** is out / (in + out), where in counts the folders that use this one and out the folders it uses. Near 0, many folders lean on it and a change ripples out; near 1, it only leans on others and is cheap to change.
- **A cycle** is a set of folders that reach each other, so none of them can become a module of its own until the cycle is cut. Each cycle is listed with its weakest edges, the cheapest to cut. Between two folders that use each other, the weaker direction is usually the one to remove.
- **The graphs** land in `.build/coupling/`: `folders.svg` with every folder, and one `cycle-N.svg` per cycle, the easier one to read. The number on an arrow is the references from one folder to the other, a thicker arrow has more, and a red arrow is in a cycle. `open .build/coupling/*.svg` opens them in the browser.
- **Change together** catches what the references miss: two places coupled through a feature, with neither naming the other.

## 🛠 Built with

<p>
<img alt="Swift 6" src="https://img.shields.io/badge/Swift_6-F05138?style=for-the-badge&logo=swift&logoColor=white" />
<img alt="SwiftUI" src="https://img.shields.io/badge/SwiftUI-0D96F6?style=for-the-badge&logo=swift&logoColor=white" />
<img alt="AppKit" src="https://img.shields.io/badge/AppKit-000000?style=for-the-badge&logo=apple&logoColor=white" />
<img alt="macOS 26" src="https://img.shields.io/badge/macOS_26-000000?style=for-the-badge&logo=apple&logoColor=white" />
<img alt="Bun" src="https://img.shields.io/badge/Bun-000000?style=for-the-badge&logo=bun&logoColor=white" />
</p>

A native Swift package with no dependencies, in Swift 6 language mode with strict concurrency. `KokoCore` holds the workspace state as a pure, unit-tested reducer with no AppKit inside; `KokoPlatform` talks to Accessibility, CoreGraphics and the event tap; `KokoSpaces` is the menu-bar app and `KokoCLI` the `koko` command. Why it is built this way is in the [ADRs](docs/adr/).

koko.spaces runs locally and makes no network calls. It is written with [Claude Code](https://docs.anthropic.com/en/docs/claude-code), with human review.

## 📚 Learn more

- 📖 **[As-built spec](docs/spec/README.md)**: what each capability does today, with evidence for every behavior
- 🔤 **[Glossary](GLOSSARY.md)**: the words used in the code, specs and tests
- 🧭 **[Architecture decisions](docs/adr/)**: why native Swift, why parking instead of Spaces, why a pure reducer
- ✅ **[Manual checks](docs/manual-checks.md)**: the steps only a person on the real Mac can run
- 🤖 **[koko skill](skills/koko/SKILL.md)**: how an agent drives koko with the `koko` command

## 🙏 Credits

[AeroSpace](https://github.com/nikitabobko/AeroSpace) showed the way with off-screen parking and per-window identity. Zone geometry, the zone overlay and focus border panels, the event tap and the Accessibility wrapper are adapted from [Plonk](https://github.com/ostapondo/Plonk) under the MIT license. See the [third-party notices](THIRD_PARTY_NOTICES.md) for file credits and licenses.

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
[sonar-gate-badge]: https://sonarcloud.io/api/project_badges/measure?project=diegorv_koko.spaces&metric=alert_status
[sonar-coverage-badge]: https://sonarcloud.io/api/project_badges/measure?project=diegorv_koko.spaces&metric=coverage
[sonar-security-badge]: https://sonarcloud.io/api/project_badges/measure?project=diegorv_koko.spaces&metric=security_rating
[sonar-url]: https://sonarcloud.io/summary/new_code?id=diegorv_koko.spaces
[license-badge]: https://img.shields.io/badge/license-MIT-blue
[license-url]: ./LICENSE
[platform-badge]: https://img.shields.io/badge/platform-macOS%2026%2B-lightgrey?logo=apple&logoColor=white
[platform-url]: https://github.com/diegorv/koko.spaces#-download
[claude-badge]: https://img.shields.io/badge/built%20with-Claude%20Code-D97757?logo=anthropic&logoColor=white
[claude-url]: https://docs.anthropic.com/en/docs/claude-code
