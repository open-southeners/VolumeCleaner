#!/usr/bin/env bash
# Updates the app's Swift packages to the newest versions project.yml (and Package.swift)
# allow, pins them in the committed App/Package.resolved and regenerates
# ThirdPartyNotices.txt to match.
#
#   scripts/update-packages.sh
#
# CI builds exactly the versions in App/Package.resolved (and caches them), so run this
# whenever project.yml's packages change or to pick up dependency updates, then commit
# App/Package.resolved and App/Resources/ThirdPartyNotices.txt together.
#
# The root Package.resolved belongs to the SwiftPM package (`swift test`, `vclean`) and is
# updated with `swift package update`. Xcode writes a fresh resolution there when the
# project has none of its own, so this script puts the root file back afterwards.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "${ROOT}"
PROJECT_RESOLVED="VolumeCleaner.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved"
SOURCE_PACKAGES="build/SourcePackages"

ROOT_BACKUP="$(mktemp)"
cp Package.resolved "${ROOT_BACKUP}"
trap 'cp "${ROOT_BACKUP}" Package.resolved; rm -f "${ROOT_BACKUP}"' EXIT

xcodegen generate --quiet
# Xcode keeps resolving to the versions it already has checked out, so start clean.
rm -f "${PROJECT_RESOLVED}"
rm -rf "${SOURCE_PACKAGES}"
xcodebuild -resolvePackageDependencies \
  -project VolumeCleaner.xcodeproj -scheme VolumeCleaner \
  -clonedSourcePackagesDirPath "${SOURCE_PACKAGES}" > /dev/null
if [[ -f "${PROJECT_RESOLVED}" ]]; then
  cp "${PROJECT_RESOLVED}" App/Package.resolved
else
  cp Package.resolved App/Package.resolved
fi
xcodegen generate --quiet

SOURCE_PACKAGES_DIR="${SOURCE_PACKAGES}" python3 scripts/generate-third-party-notices.py
git --no-pager diff --stat -- App/Package.resolved App/Resources/ThirdPartyNotices.txt
