#!/bin/bash
set -eu
cd "$(dirname "$0")"
tool="/Applications/Xcode.app/Contents/Applications/Icon Composer.app/Contents/Executables/ictool"
mkdir -p rendus
for doc in IconComposer/*.icon; do
  if [[ -n "${ONLY:-}" && "$doc" != *"$ONLY"* ]]; then continue; fi
  key=$(basename "$doc" | cut -c1-2)
  for variant in Default Dark ClearLight ClearDark TintedLight TintedDark; do
    args=()
    case "$variant" in Tinted*) args=(--tint-color 0.61 --tint-strength 0.8) ;; esac
    "$tool" "$PWD/$doc" --export-image --output-file "$PWD/rendus/$key-$variant.png" --platform macOS --rendition "$variant" --width 512 --height 512 --scale 1 --design-generation 27 "${args[@]}" > /dev/null
  done
  for size in 32 64; do
    "$tool" "$PWD/$doc" --export-image --output-file "$PWD/rendus/$key-$size.png" --platform macOS --rendition Default --width "$size" --height "$size" --scale 1 --design-generation 27 > /dev/null
  done
  "$tool" "$PWD/$doc" --export-image --output-file "$PWD/rendus/$key-iOS.png" --platform iOS --rendition Default --width 512 --height 512 --scale 1 --design-generation 27 >/dev/null
  echo "$key OK"
done
