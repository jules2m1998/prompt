#!/bin/bash
# Builds Prompt.app without opening Xcode, from the command line.
# Usage: scripts/build-app.sh [debug|release]
set -euo pipefail
cd "$(dirname "$0")/.."
config="${1:-release}"
# SwiftUI macros require Xcode's toolchain. If xcode-select
# points to the Command Line Tools, use Xcode without changing the system setting.
if [[ -z "${DEVELOPER_DIR:-}" && -d /Applications/Xcode.app/Contents/Developer ]]; then
  export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi
swift build -c "$config"
bin="$(swift build -c "$config" --show-bin-path)"
app="build/Prompt.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$bin/Prompt" "$app/Contents/MacOS/Prompt"
cp -R "$bin/Prompt_Prompt.bundle" "$app/Contents/Resources/"
cp scripts/Info.plist "$app/Contents/Info.plist"

# S3 icon from the 1,024 px render in the identity folder.
icon="../../identite/Prompt/Prompt-1024.png"
if [[ -f "$icon" ]]; then
  set="build/Prompt.iconset"
  rm -rf "$set"; mkdir -p "$set"
  for size in 16 32 128 256 512; do
    sips -z "$size" "$size" "$icon" --out "$set/icon_${size}x${size}.png" >/dev/null
    double=$((size * 2))
    sips -z "$double" "$double" "$icon" --out "$set/icon_${size}x${size}@2x.png" >/dev/null
  done
  iconutil -c icns "$set" -o "$app/Contents/Resources/Prompt.icns"
  rm -rf "$set"
fi

# Local ad hoc signature. No distribution.
codesign --force --sign - --entitlements scripts/Prompt.entitlements "$app" >/dev/null 2>&1 \
  || codesign --force --sign - "$app"
echo "$PWD/$app"
