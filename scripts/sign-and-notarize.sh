#!/usr/bin/env bash
# Signs VolumeCleaner.app with a Developer ID Application certificate (hardened runtime,
# secure timestamp), has Apple notarize it, staples the ticket and writes the zip
# that gets released.
#
#   scripts/sign-and-notarize.sh <path/to/VolumeCleaner.app> <output.zip>
#
# The app has no entitlements: it isn't sandboxed, and running tools (npm, docker,
# brew…) as subprocesses needs no hardened-runtime exception.
#
# Environment:
#   SIGN_IDENTITY     Signing identity; default "Developer ID Application".
#                     "-" signs ad hoc, to check the script locally (needs SKIP_NOTARIZE=1).
#   SIGN_KEYCHAIN     Keychain holding it (CI uses a temporary one); optional.
#   Notarization credentials, one of:
#     APPLE_NOTARY_KEY_BASE64 + APPLE_NOTARY_KEY_ID + APPLE_NOTARY_ISSUER_ID
#                       an App Store Connect API key: the base64 of its .p8 file,
#                       its key ID and its issuer ID (CI)
#     NOTARY_PROFILE                              a `notarytool store-credentials` profile
#   SKIP_NOTARIZE=1   Only sign (for checking the signature locally).
set -euo pipefail

APP="${1:?usage: sign-and-notarize.sh <VolumeCleaner.app> <output.zip>}"
ZIP="${2:?usage: sign-and-notarize.sh <VolumeCleaner.app> <output.zip>}"
IDENTITY="${SIGN_IDENTITY:-Developer ID Application}"

keychain_args=()
if [[ -n "${SIGN_KEYCHAIN:-}" ]]; then
  keychain_args=(--keychain "${SIGN_KEYCHAIN}")
fi

# Ad-hoc signatures can't carry a secure timestamp, nor be notarized.
timestamp=(--timestamp)
if [[ "${IDENTITY}" == "-" ]]; then
  if [[ "${SKIP_NOTARIZE:-}" != "1" ]]; then
    echo "error: an ad-hoc signature can't be notarized; set SKIP_NOTARIZE=1" >&2
    exit 1
  fi
  timestamp=(--timestamp=none)
fi

sign() {
  codesign --force --options runtime "${timestamp[@]}" "$@" \
    --sign "${IDENTITY}" ${keychain_args[@]+"${keychain_args[@]}"}
}

# Inside out: Sparkle's helpers and framework, then the app around them. Sparkle's
# Downloader service is sandboxed with its own entitlements, which it keeps.
SPARKLE="${APP}/Contents/Frameworks/Sparkle.framework"
if [[ -d "${SPARKLE}" ]]; then
  echo "Signing ${SPARKLE} as \"${IDENTITY}\""
  sign "${SPARKLE}/Versions/B/XPCServices/Installer.xpc"
  sign --preserve-metadata=entitlements "${SPARKLE}/Versions/B/XPCServices/Downloader.xpc"
  sign "${SPARKLE}/Versions/B/Autoupdate"
  sign "${SPARKLE}/Versions/B/Updater.app"
  sign "${SPARKLE}"
fi
echo "Signing ${APP} as \"${IDENTITY}\""
sign "${APP}"
codesign --verify --strict --deep --verbose=2 "${APP}"

rm -f "${ZIP}"
ditto -c -k --keepParent "${APP}" "${ZIP}"

if [[ "${SKIP_NOTARIZE:-}" == "1" ]]; then
  echo "Signed only (SKIP_NOTARIZE=1): ${ZIP}"
  exit 0
fi

if [[ -n "${APPLE_NOTARY_KEY_BASE64:-}" ]]; then
  KEY_DIR="$(mktemp -d)"
  trap 'rm -rf "${KEY_DIR}"' EXIT
  (umask 077 && printf '%s' "${APPLE_NOTARY_KEY_BASE64}" | base64 --decode > "${KEY_DIR}/AuthKey.p8")
  credentials=(--key "${KEY_DIR}/AuthKey.p8" --key-id "${APPLE_NOTARY_KEY_ID:?}" --issuer "${APPLE_NOTARY_ISSUER_ID:?}")
elif [[ -n "${NOTARY_PROFILE:-}" ]]; then
  credentials=(--keychain-profile "${NOTARY_PROFILE}")
else
  echo "error: set APPLE_NOTARY_KEY_BASE64/APPLE_NOTARY_KEY_ID/APPLE_NOTARY_ISSUER_ID or NOTARY_PROFILE to notarize" >&2
  exit 1
fi

echo "Submitting for notarization"
RESULT="$(xcrun notarytool submit "${ZIP}" "${credentials[@]}" --wait --output-format json)"
echo "${RESULT}"
STATUS="$(/usr/bin/plutil -extract status raw - <<<"${RESULT}" 2>/dev/null || echo unknown)"
if [[ "${STATUS}" != "Accepted" ]]; then
  ID="$(/usr/bin/plutil -extract id raw - <<<"${RESULT}" 2>/dev/null || true)"
  [[ -n "${ID}" ]] && xcrun notarytool log "${ID}" "${credentials[@]}" || true
  echo "error: notarization finished as ${STATUS}" >&2
  exit 1
fi

# The ticket goes on the app, so the zip is made again after stapling.
xcrun stapler staple "${APP}"
xcrun stapler validate "${APP}"
spctl --assess --type execute --verbose=2 "${APP}"

rm -f "${ZIP}"
ditto -c -k --keepParent "${APP}" "${ZIP}"
echo "Signed and notarized: ${ZIP}"
