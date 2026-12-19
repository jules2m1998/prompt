#!/bin/bash
# Prepares Prompt.app for distribution outside the Mac App Store:
# Developer ID signature with the hardened runtime, then a zip archive.
# Notarisation only runs when a notary profile is given.
#
# NOT TESTED: no Developer ID identity was available when this was written.
# Nothing here publishes the application; it only produces local files,
# except the notarisation step, which uploads the archive to Apple.
#
# Usage:
#   PROMPT_SIGN_IDENTITY="Developer ID Application: Name (TEAMID)" scripts/package.sh
#   PROMPT_SIGN_IDENTITY="…" PROMPT_NOTARY_PROFILE=prompt-notary scripts/package.sh
set -euo pipefail
cd "$(dirname "$0")/.."

identity="${PROMPT_SIGN_IDENTITY:-}"
if [[ -z "$identity" ]]; then
  echo "PROMPT_SIGN_IDENTITY is not set." >&2
  echo "Available signing identities:" >&2
  security find-identity -v -p codesigning >&2 || true
  exit 2
fi

scripts/check-privacy.sh
scripts/build-app.sh release >/dev/null
app="build/Prompt.app"
archive="build/Prompt.zip"

codesign --force --options runtime --timestamp \
  --entitlements scripts/Distribution.entitlements --sign "$identity" "$app"
codesign --verify --strict --verbose=2 "$app"

rm -f "$archive"
ditto -c -k --keepParent "$app" "$archive"
echo "Signed archive: $PWD/$archive"

profile="${PROMPT_NOTARY_PROFILE:-}"
if [[ -z "$profile" ]]; then
  echo "Not notarised. To notarise, store credentials once with"
  echo "  xcrun notarytool store-credentials <profile>"
  echo "then run this script again with PROMPT_NOTARY_PROFILE=<profile>."
  exit 0
fi

xcrun notarytool submit "$archive" --keychain-profile "$profile" --wait
xcrun stapler staple "$app"
rm -f "$archive"
ditto -c -k --keepParent "$app" "$archive"
spctl --assess --type execute --verbose=2 "$app"
echo "Notarised archive: $PWD/$archive"
