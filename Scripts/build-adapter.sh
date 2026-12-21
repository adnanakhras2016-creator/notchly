#!/bin/bash
# Builds the Now Playing helper (BSD-3-Clause, github.com/ungive/mediaremote-adapter)
# with the plain compiler, because CMake is not required for it. The result is
# bundled with the app but never linked: the Perl script loads it.
#
# Output: build/adapter/{mediaremote-adapter.pl, MediaRemoteAdapter.framework, LICENSE}
set -euo pipefail
cd "$(dirname "$0")/.."

TAG=v0.9.1
SRC=build/adapter-src
OUT=build/adapter

if [ -f "$OUT/MediaRemoteAdapter.framework/MediaRemoteAdapter" ] && [ -f "$OUT/.tag-$TAG" ]; then exit 0; fi

rm -rf "$SRC" "$OUT"
mkdir -p build "$OUT"
git clone --quiet --depth 1 --branch "$TAG" https://github.com/ungive/mediaremote-adapter "$SRC"

FW="$OUT/MediaRemoteAdapter.framework"
mkdir -p "$FW/Versions/A/Resources" "$FW/Versions/A/Headers"
clang -fobjc-arc -fvisibility=default -dynamiclib \
  -arch arm64 -arch x86_64 -mmacosx-version-min=14.0 \
  -I "$SRC/include" -I "$SRC/src" \
  $(ls "$SRC"/src/adapter/*.m | grep -v '/test.m$') "$SRC/src/adapter/test.m" \
  "$SRC"/src/private/MediaRemote.m "$SRC"/src/utility/*.m \
  -framework Foundation -framework AppKit -framework UniformTypeIdentifiers \
  -install_name "@rpath/MediaRemoteAdapter.framework/Versions/A/MediaRemoteAdapter" \
  -o "$FW/Versions/A/MediaRemoteAdapter"
cp "$SRC/include/MediaRemoteAdapter.h" "$FW/Versions/A/Headers/"
cat > "$FW/Versions/A/Resources/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>MediaRemoteAdapter</string>
<key>CFBundleIdentifier</key><string>com.vandenbe.MediaRemoteAdapter</string>
<key>CFBundleName</key><string>MediaRemoteAdapter</string>
<key>CFBundlePackageType</key><string>FMWK</string>
<key>CFBundleShortVersionString</key><string>0.1</string>
<key>CFBundleVersion</key><string>0.1.0</string>
</dict></plist>
PLIST
ln -s A "$FW/Versions/Current"
ln -s Versions/Current/MediaRemoteAdapter "$FW/MediaRemoteAdapter"
ln -s Versions/Current/Resources "$FW/Resources"
ln -s Versions/Current/Headers "$FW/Headers"
codesign --force --deep --sign - "$FW" >/dev/null 2>&1

cp "$SRC/bin/mediaremote-adapter.pl" "$OUT/mediaremote-adapter.pl"
cp "$SRC/LICENSE" "$OUT/LICENSE"
touch "$OUT/.tag-$TAG"
