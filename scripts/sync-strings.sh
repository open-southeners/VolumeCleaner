#!/usr/bin/env bash
# Adds the text the code uses to the string catalogs and marks text it no longer uses as
# stale, the way building in Xcode does:
#
#   scripts/sync-strings.sh
#
# App/Resources/Localizable.xcstrings holds the app's text, and
# Sources/VolumeCleanerCore/Resources/Localizable.xcstrings the core's (catalog
# descriptions, tips, cleanup steps). Run it after changing text the app shows, then
# translate the new entries and commit both catalogs.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "${ROOT}"
DERIVED="build/StringsData"

xcodegen generate --quiet
xcodebuild -scheme VolumeCleaner -destination 'platform=macOS,arch=arm64' \
    -derivedDataPath "${DERIVED}" build -quiet

INTERMEDIATES="${DERIVED}/Build/Intermediates.noindex/VolumeCleaner.build/Debug"

sync() {
    local catalog="$1" objects="$2"
    local files=()
    while IFS= read -r file; do files+=(--stringsdata "${file}"); done \
        < <(find "${INTERMEDIATES}/${objects}" -name '*.stringsdata')
    xcrun xcstringstool sync "${catalog}" "${files[@]}"
}

sync App/Resources/Localizable.xcstrings VolumeCleaner.build
sync Sources/VolumeCleanerCore/Resources/Localizable.xcstrings VolumeCleanerCore-t.build
echo "String catalogs are up to date."
