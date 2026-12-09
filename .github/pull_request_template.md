<!-- See CONTRIBUTING.md for the pull request checklist. Mark the PR as a draft while it's a work in progress. -->

## What and why

<!-- What this changes and why. Link the issue it closes: "Closes #123". -->

## Release note

<!-- One or two sentences for users of the release: what changed for them. Write "None" for tests, refactors and contributor docs. Don't edit CHANGELOG.md: the maintainers write it from this note when they release. -->

## Screenshots

<!-- For changes to the UI: before and after. Scan a folder with nothing private in it, so no personal names or paths show. Delete this section otherwise. -->

## Checks

- [ ] `swift test` passes
- [ ] The app builds (`xcodegen generate`, then `xcodebuild -project VolumeCleaner.xcodeproj -scheme VolumeCleaner build`)
- [ ] New behaviour has a test that fails without it, and tests only touch their own temporary folders
- [ ] `App/Package.resolved` and `ThirdPartyNotices.txt` are regenerated, if a package changed
