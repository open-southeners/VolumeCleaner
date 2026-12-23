<p align="center">
  <img src="docs/images/icon.png" width="128" height="128" alt="VolumeCleaner app icon">
</p>

<h1 align="center">VolumeCleaner</h1>

<p align="center">
  See what fills your disks and clean the caches developer tools leave behind.
</p>

<p align="center">
  <img src="docs/images/size-tree.png" width="760" alt="The size tree of a Developer folder: projects sorted by size, coloured dots for their ecosystems, a Rust target folder tagged, and ecosystem totals above the list">
</p>

<table align="center">
  <tr>
    <td><img src="docs/images/caches.png" width="380" alt="Caches &amp; Tools: unused and full totals, project dependencies, and each package manager's cache with what each cleanup would free"></td>
    <td><img src="docs/images/tips.png" width="380" alt="Tips: removing dependencies from projects untouched for months, and installing Python environments from one cache with uv, each listing the folders it found"></td>
  </tr>
</table>

A size tree for any volume or folder, in the spirit of TreeSize, plus a catalog of the caches and build folders that
developer tools recreate on their own, with a safe way to clean each. The app needs macOS 14 or later and runs
on Apple silicon and Intel, in English, Spanish, Catalan, French, German, Italian and Brazilian Portuguese (Settings
has a language picker). The same engine powers `vclean`, a command-line tool in English that also runs on Linux.

## Features

### Size tree
- Any volume or folder, heaviest entries first at every level, with share of parent, file count and last change
- Project folders marked with their ecosystem's colour (JavaScript, Rust, Apple platforms, Python, PHP, Go…),
  rebuildable folders such as `node_modules` or `target` tagged, and a filter for one ecosystem at a time
- Show in Finder and Move to Trash from the context menu

### Caches & Tools
- A coloured bar of the startup disk: how much each kind of cache takes, everything else, and free space
- Known locations (npm, Yarn, pnpm, Bun, Composer, Homebrew, CocoaPods, pip, SwiftPM, Go, Cargo, Gradle, Maven,
  Docker, Apple's `container`, Xcode, simulators, Playwright and more) with their size on disk
- Caches of Safari, Chrome, Edge, Firefox, Brave, Arc, Opera and Vivaldi, never their history, cookies or passwords
- Browser profiles that Playwright MCP and Chrome DevTools MCP leave behind, sign-ins included
- **Unused** cleanup removes only what has not been used for a while (30 days by default); **Full**
  removes everything that can be downloaded or rebuilt. Both show what they would free before you run them,
  and the numbers update when a cleanup finishes
- Where a tool has its own command (`npm cache clean`, `brew cleanup`, `docker system prune`…) that command is
  used; plain deletion is the fallback

### Project dependencies
- The `node_modules`, `vendor`, `target`, `Pods`, `.build`, `.venv`… folders of the projects your scans found,
  emptied for projects you have not changed in a while (unused) or for all of them (full)
- Folders git tracks are left alone, and each folder is checked again right before it is emptied

### Tips
- Suggestions from what a scan finds: one package store shared by Bun, npm or Yarn projects (such as
  `globalStore = true` in `~/.bunfig.toml`), one Cargo `target` folder for all Rust projects, Python
  environments from uv's cache, old Xcode archives, and projects you haven't touched in months
- Each tip lists the folders it found, with a way to jump to them in the size tree

## Install

With [Homebrew](https://brew.sh):

```bash
brew install --cask open-southeners/tap/volume-cleaner
```

Or download `VolumeCleaner-X.Y.Z.zip` from [Releases](https://github.com/open-southeners/VolumeCleaner/releases),
unzip it and move VolumeCleaner.app to Applications. Releases are universal (Apple silicon and Intel), signed
with Developer ID and notarized.

## Updates

The app updates itself with [Sparkle](https://sparkle-project.org): it checks the latest release (once a day
when automatic checks are on), and **Check for Updates…** in the app menu checks at once. Downloads are
verified against the app's signing key before they are installed. Settings has the automatic-check switch.
With Homebrew, `brew upgrade --cask volume-cleaner` works too.

## Layout

| Path | What |
| --- | --- |
| `Sources/VolumeCleanerCore` | Scanner, cleanup catalog and cleaner. Foundation and POSIX only. |
| `Sources/vclean` | Command-line tool on top of the core. |
| `App` | The SwiftUI app. |
| `Tests/VolumeCleanerCoreTests` | Tests of the core, run against temporary folders. |

## Build

The Xcode project is generated with [XcodeGen](https://github.com/yonaskolb/XcodeGen):

```bash
xcodegen generate
```

```bash
xcodebuild -project VolumeCleaner.xcodeproj -scheme VolumeCleaner -derivedDataPath build build
```

Core tests and the CLI use SwiftPM:

```bash
swift test
```

```bash
swift run vclean targets
```

On Linux, for instance in the official Swift image with Apple's `container` (or Docker):

```bash
container run --rm -v "$PWD":/src -w /src swift:6.2 swift test --scratch-path /tmp/build
```

## Releases

For maintainers. `MARKETING_VERSION` in `project.yml` is the app's only version. To release: bump it, move the
`## [Unreleased]` entries of `CHANGELOG.md` under `## [X.Y.Z] - <date>`, commit, and push a tag `X.Y.Z` (no `v`;
a suffix such as `-beta.1` makes a prerelease). The release workflow fails if the tag doesn't match
`MARKETING_VERSION`, then builds a universal app, signs and notarizes it (`scripts/sign-and-notarize.sh`),
writes the Sparkle appcast (`scripts/make-appcast.py`, not for prereleases) and publishes the release with that
`CHANGELOG.md` section as its notes.

Secrets: `APPLE_CERTIFICATE`, `APPLE_CERTIFICATE_PASSWORD`, `APPLE_TEAM_ID`, `APPLE_NOTARY_KEY_BASE64`
and the variables `APPLE_NOTARY_KEY_ID` and `APPLE_NOTARY_ISSUER_ID` (Developer ID signing, and notarization
with an App Store Connect API key) and `SPARKLE_PRIVATE_KEY` (signs updates) are required.
`HOMEBREW_TAP_TOKEN` (optional) asks the tap to update the cask at once; `TELEGRAM_BOT_TOKEN` and
`TELEGRAM_CHAT_ID` announce the release.

The app's Swift packages are pinned in `App/Package.resolved`; `scripts/update-packages.sh` updates them and
regenerates `App/Resources/ThirdPartyNotices.txt`.

## Command line

```
vclean volumes                         mounted volumes with used and free space
vclean scan <path> [--depth N --top N] heaviest folders and files under a path
vclean projects <path> [--top N]       projects found under a path, biggest rebuildable folders first
vclean projects <path> --clean [--mode unused|full] [--days N] [--dry-run] [--yes]
                                       empty the projects' dependency and build folders
vclean tips <path> [--days N] [--no-alternatives]
                                       settings and tools that would change how much space they take
vclean targets [--days N] [--all]      known caches: size, unused and full estimates
vclean clean <id>… [--mode unused|full] [--days N] [--dry-run] [--yes]
```

## Good to know

- **Full Disk Access.** Without it macOS asks before protected folders are read (the scan waits while a
  prompt is open) and Mail, Messages and the Trash cannot be measured. Grant it in System Settings › Privacy &
  Security › Full Disk Access.
- **Not sandboxed.** Scanning whole volumes and running tools needs unrestricted access. A sandboxed edition
  can reuse the core with `NoCommandRunner`, which makes every cleanup use its file-deletion fallback.
- **Sizes are space on disk**, hard links counted once. APFS clones are counted per copy, so a total can
  exceed what the volume reports as used.
- **"Unused"** is the latest of a file's access, modification and status-change times. File systems update
  access times lazily, so this errs towards keeping things.
- **Adding a location** is one entry in `Sources/VolumeCleanerCore/Catalog/CleanupCatalog.swift`. Tests check
  that no entry can delete outside the folders it declares or touch a protected folder.

## Credits

- **[Sparkle](https://sparkle-project.org)** for in-app updates (MIT; its license ships in the app under
  Settings).
- **App icon:** the drive glyph was generated with OpenAI's GPT Image (through Codex) and composed in Apple's
  Icon Composer (`App/Resources/AppIcon.icon`).

## License

MIT. See [LICENSE](LICENSE).
