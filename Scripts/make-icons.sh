#!/bin/bash
# Generates the asset catalog's AppIcon from docs/images/icon-1024.png.
set -euo pipefail
cd "$(dirname "$0")/.."
SRC=docs/images/icon-1024.png
SET=App/Resources/Assets.xcassets/AppIcon.appiconset
mkdir -p "$SET"
echo '{ "info": { "author": "xcode", "version": 1 } }' > App/Resources/Assets.xcassets/Contents.json
entries=""
for size in 16 32 128 256 512; do
  for scale in 1 2; do
    px=$((size * scale))
    name="icon_${size}x${size}@${scale}x.png"
    sips -z $px $px "$SRC" --out "$SET/$name" >/dev/null
    entries="$entries{ \"idiom\": \"mac\", \"size\": \"${size}x${size}\", \"scale\": \"${scale}x\", \"filename\": \"$name\" },"
  done
done
echo "{ \"images\": [${entries%,}], \"info\": { \"author\": \"xcode\", \"version\": 1 } }" > "$SET/Contents.json"
