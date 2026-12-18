# Contributing to VolumeCleaner

Thank you for your interest in contributing! This document covers how changes get into VolumeCleaner: setup, issues, the pull request checklist, review and releases.

Questions and ideas go to [Discussions](https://github.com/open-southeners/VolumeCleaner/discussions); bugs, feature requests and agreed work go to [issues](https://github.com/open-southeners/VolumeCleaner/issues).

## Code of Conduct

This project follows the [Contributor Covenant Code of Conduct](CODE_OF_CONDUCT.md). By participating, you are expected to uphold this code.

## Getting Started

### Prerequisites

- **macOS 14** or later to run the app
- **Xcode 26** or later to build it (the app icon is an Icon Composer `.icon`)
- **[XcodeGen](https://github.com/yonaskolb/XcodeGen)**: `brew install xcodegen`
- For the Linux tests: Apple's [`container`](https://github.com/apple/container) or Docker, with the official `swift:6.2` image

### Development Setup

```bash
git clone https://github.com/open-southeners/VolumeCleaner.git
cd VolumeCleaner

# Generate the Xcode project (it's gitignored) and build the app
xcodegen generate
xcodebuild -project VolumeCleaner.xcodeproj -scheme VolumeCleaner -derivedDataPath build build

# Test the core, and try the CLI
swift test
swift run vclean targets
```

On Linux, for instance in the official Swift image with Apple's `container` (or Docker):

```bash
container run --rm -v "$PWD":/src -w /src swift:6.2 swift test --scratch-path /tmp/build
```

### Project Structure

```
Sources/VolumeCleanerCore/  Scanner, cleanup catalog and cleaner. Foundation and POSIX only.
Sources/CFTS/               fts(3) for Linux, which Swift's Glibc module leaves out
Sources/vclean/             Command-line tool on top of the core
App/                        The SwiftUI app: Models, Views, Support
Tests/                      Swift Testing suites of the core, run against temporary folders
scripts/                    Release, signing and package scripts
```

Logic goes in `VolumeCleanerCore`, where it is tested on macOS and Linux; the app and `vclean` stay thin. The code uses Swift 6 strict concurrency, Observation (`@MainActor @Observable` models) rather than `ObservableObject`, and Swift Testing rather than XCTest. The core must keep building on Linux: no AppKit, SwiftUI or other Apple-only frameworks there.

## Development Workflow

### The Xcode project

The project is generated from `project.yml`. Never edit `VolumeCleaner.xcodeproj` by hand: edit `project.yml` and run `xcodegen generate`. New files under `App/` are picked up automatically, but regenerate after adding or removing files.

### Running Tests

```bash
# Everything
swift test

# One suite
swift test --filter CleanupEngineTests
```

CI runs them on macOS and, in the `swift:6.2` image, on Linux.

**Tests must never delete real data.** They only create, scan and clean their own temporary folders (`Fixture`), and run tools through a fake command runner, never the real `npm`, `brew` or `docker`. Never point a test or a manual check at your home folder or a real cache; use `--dry-run` with `vclean` when you try a cleanup by hand.

### Adding a location

A new cache or tool is one entry in `Sources/VolumeCleanerCore/Catalog/CleanupCatalog.swift`. The tests check that no entry can delete outside the folders it declares or touch a protected folder; add a test for anything the entry does beyond that, such as its own clean command.

### Text and translations

Text the app shows lives in two string catalogs: `App/Resources/Localizable.xcstrings` for the app and `Sources/VolumeCleanerCore/Resources/Localizable.xcstrings` for the core (cleanup descriptions, tips, cleanup steps). In the core, wrap user-facing text in `localized("…")`; in the app, use SwiftUI's text views or `String(localized:)`. Pass a number into the sentence rather than building English plurals, and give the catalog plural forms for it. After changing text, run `scripts/sync-strings.sh` to add it to the catalogs, translate the new entries for every language, and commit both catalogs. `vclean` stays in English.

### Dependencies and licenses

The SwiftPM package pins its dependencies in the root `Package.resolved` (`swift package update` changes them). The Xcode project pins the app's in `App/Package.resolved`, which `xcodegen generate` copies into the project; CI builds exactly those versions. To change them, run `scripts/update-packages.sh`, then commit `App/Package.resolved` together with the regenerated `App/Resources/ThirdPartyNotices.txt`.

Every package linked into the app must have its license in `ThirdPartyNotices.txt` (today only Sparkle; `vclean`'s swift-argument-parser isn't in the app). Add a dependency only when it's mature, maintained and under a license that allows this, and say why in the pull request.

## Making Changes

### Before You Start

- Look through [open issues](https://github.com/open-southeners/VolumeCleaner/issues) and [pull requests](https://github.com/open-southeners/VolumeCleaner/pulls) so you don't duplicate someone's work.
- **Recommended: work from an issue and get it assigned to you.** Comment on the issue you want to take (or open one); once it's assigned to you, others know it's taken.
- **Talk first about anything bigger:** a new screen, a new dependency, a change to what a cleanup may delete, or a hardened-runtime entitlement. The maintainers keep maintaining a feature long after it's merged, so an issue or discussion first avoids work that can't be merged.

### Keep Pull Requests Small

- **One task per pull request.** Small pull requests conflict less, are faster to review and can ship in separate releases.
- **Drafts are work in progress.** They aren't reviewed until you mark them ready.

### AI-Assisted Contributions

Contributions written with AI tools are welcome, and so are those written by hand. You're responsible for what you submit: you've built it, run it, read it, and can answer questions about it in review.

### Pull Request Checklist

1. Fork the repository and create a branch from `main`. Keep **Allow edits by maintainers** ticked.
2. `swift test` passes and the app builds (see above).
3. New behaviour has a test that fails without it, and the tests only touch their own temporary folders.
4. UI changes include before and after screenshots, of a scan with nothing private in it.
5. The pull request description has a **Release note** for anything a user would notice, written for users. Don't edit `CHANGELOG.md`: the maintainers write it from these notes when they release.
6. Commits are focused, one logical change each, with short messages that say what changed.
7. Open the pull request against `main`, linking the issue it closes.

### Review

- Every pull request is built by CI on macOS and tested on macOS and Linux.
- Changes to the paths in [`.github/CODEOWNERS`](.github/CODEOWNERS) need the maintainer's review: CI and release workflows, build settings, dependencies, what cleanups may delete and these project documents.

## Reporting Bugs

- Use the **Bug report** form on the [new issue](https://github.com/open-southeners/VolumeCleaner/issues/new/choose) page.
- Include the version from **About VolumeCleaner**, your macOS version, the steps to reproduce and, for the CLI, the `vclean` command.
- Security vulnerabilities don't go in public issues: see [SECURITY.md](SECURITY.md).

## Feature Requests

Start a [discussion](https://github.com/open-southeners/VolumeCleaner/discussions) for an idea you want to talk through, or use the **Feature request** form for a concrete request. Describe the use case and the behaviour you expect.

## Release Process

Releases are automated with GitHub Actions. A maintainer bumps `MARKETING_VERSION` in `project.yml`, writes the release's `CHANGELOG.md` section from the merged pull requests' release notes, and pushes a tag `x.y.z` (no `v` prefix). The workflow builds a universal app, signs it with Developer ID, notarizes it, publishes a GitHub Release with the changelog section as its notes and the appcast in-app updates read, and asks the Homebrew tap to update its cask.

## License

By contributing, you agree that your contributions will be licensed under the [MIT License](LICENSE).
