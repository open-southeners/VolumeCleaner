# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.2.0] - 2026-12-24

VolumeCleaner now speaks seven languages, cleans up after web browsers and AI coding agents, and shows what fills your startup disk at a glance.

### Added

- **Seven languages**: Spanish, Catalan, French, German, Italian and Brazilian Portuguese join English. Pick one in Settings › Language, or follow the system's.
- **Startup disk bar** at the top of Caches & Tools: a coloured section for each kind of cache, everything else and free space, with their sizes.
- **Web browsers** in Caches & Tools: the caches of Safari, Chrome, Edge, Firefox, Brave, Arc, Opera and Vivaldi. History, cookies and passwords are never touched. Safari's cache needs Full Disk Access to be measured.
- **AI coding agents** in Caches & Tools: old conversations, logs and caches of Claude Code, Codex and OpenCode. **Unused** removes only conversations you haven't continued recently; removed conversations can't be resumed. Claude Code's project memory is always kept.
- **MCP browser profiles**: the browser profiles that Playwright MCP and Chrome DevTools MCP leave behind, removed whole, sign-ins included. Your own browser isn't affected.

### Changed

- The **Conservative** cleanup is now called **Unused**. In `vclean` it is `--mode unused`; `--mode conservative` still works.
- Scanning a volume shows its progress as a percentage of the used space, and scanning a folder shows how many items it has read.
- Cleanups whose size can't be known beforehand show a small question mark instead of a long text.
- New app icon: a white drive with a mint storage bar on a dark tile, matching the other Open Southeners Mac apps.

### Fixed

- The app no longer keeps asking for Full Disk Access it already has.

## [0.1.0] - 2026-12-09

The first release of VolumeCleaner: see what fills your disks and clean the caches developer tools leave behind.

### Added

- **Size tree** of any volume or folder, heaviest entries first at every level, with Move to Trash and Show in Finder.
- **Caches & Tools**: the caches of npm, Yarn, pnpm, Bun, Composer, Homebrew, CocoaPods, pip, SwiftPM, Go, Cargo, Gradle, Maven, Docker, Apple's `container`, Xcode, simulators, Playwright and more, with their size on disk. **Conservative** cleanup removes only what hasn't been used for 30 days; **Full** removes everything that can be downloaded or rebuilt. Each shows what it would free first, and uses the tool's own command (`npm cache clean`, `brew cleanup`, `docker system prune`…) where there is one.
- **Project dependencies**: empties the `node_modules`, `vendor`, `target`, `Pods`, `.build`, `.venv`… folders of the projects a scan finds, for projects you haven't changed in a while or for all of them. Folders git tracks are never touched.
- **Ecosystem colours** in the size tree mark each project's package managers, with a filter to show one ecosystem at a time.
- **Tips** from what a scan finds: sharing one package store between Bun, npm or Yarn projects (such as `globalStore = true` in `~/.bunfig.toml`), building all Cargo projects into one `target` folder, installing Python environments with uv, reviewing old Xcode archives, and clearing dependencies from projects you haven't touched in a while.
- **`vclean`** command-line tool with the same scanning, cleanup, projects and tips, also for Linux.
- Updates itself with **Check for Updates…** in the app menu; automatic checks can be turned off in Settings.
- Install with Homebrew: `brew install --cask open-southeners/tap/volume-cleaner`.

[Unreleased]: https://github.com/open-southeners/VolumeCleaner/compare/0.2.0...HEAD
[0.2.0]: https://github.com/open-southeners/VolumeCleaner/compare/0.1.0...0.2.0
[0.1.0]: https://github.com/open-southeners/VolumeCleaner/releases/tag/0.1.0
