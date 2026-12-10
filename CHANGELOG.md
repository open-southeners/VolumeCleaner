# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Changed

- New app icon: a white drive with a mint storage bar on a dark tile, matching the other Open Southeners Mac apps.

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

[Unreleased]: https://github.com/open-southeners/VolumeCleaner/compare/0.1.0...HEAD
[0.1.0]: https://github.com/open-southeners/VolumeCleaner/releases/tag/0.1.0
