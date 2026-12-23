#!/bin/bash
# Builds a runnable debug .app with the Swift toolchain alone (no Xcode, no
# XcodeGen). The real build is `xcodegen generate` + `xcodebuild`; this is the
# fallback for a machine with only the Command Line Tools.
set -euo pipefail
cd "$(dirname "$0")/.."

APP_NAME=$(sed -n 's/^ *APP_NAME: *//p' project.yml | head -1)
BUNDLE_ID=$(sed -n 's/^ *BUNDLE_ID: *//p' project.yml | head -1)
ARCH=$(uname -m)
OUT="build/dev/${APP_NAME}.app"

./Scripts/build-adapter.sh
swift build --package-path Packages/NotchCore -c debug >/dev/null
BIN=$(swift build --package-path Packages/NotchCore -c debug --show-bin-path)

rm -rf "$OUT"
mkdir -p "$OUT/Contents/MacOS" "$OUT/Contents/Resources"

swiftc -swift-version 5 -strict-concurrency=complete -Onone -g \
  -target "${ARCH}-apple-macos14.0" -parse-as-library \
  -I "$BIN/Modules" -L "$BIN" -lNotchCore \
  $(find App -name '*.swift') $(ls "$BIN"/Adhan.build/*.o) \
  -o "$OUT/Contents/MacOS/${APP_NAME}"

# Claude Code hook helper: one small tool, no app code, bundled as a resource.
swiftc -swift-version 5 -O -target "${ARCH}-apple-macos14.0" \
  Helper/main.swift Packages/NotchCore/Sources/NotchCore/ClaudeCore.swift \
  -o "$OUT/Contents/Resources/claude-hook"

sed -e "s/\$(EXECUTABLE_NAME)/${APP_NAME}/" \
    -e "s/\$(PRODUCT_BUNDLE_IDENTIFIER)/${BUNDLE_ID}/" \
    -e "s/\$(APP_NAME)/${APP_NAME}/" \
    -e "s/\$(MACOSX_DEPLOYMENT_TARGET)/14.0/" \
    Config/Info.plist > "$OUT/Contents/Info.plist"

for LANG in ar en; do mkdir -p "$OUT/Contents/Resources/$LANG.lproj"; done
python3 - "$OUT/Contents/Resources" <<'PY'
import json, plistlib, sys
root = sys.argv[1]
cat = json.load(open("App/Resources/Localizable.xcstrings"))
esc = lambda t: t.replace("\\", "\\\\").replace('"', '\\"')
for lang in ("ar", "en"):
    folder = root + "/" + lang + ".lproj"
    plain, plural = {}, {}
    for key, entry in cat["strings"].items():
        loc = entry["localizations"].get(lang)
        if not loc:
            continue
        if "stringUnit" in loc:
            plain[key] = loc["stringUnit"]["value"]
        else:
            forms = loc["variations"]["plural"]
            spec = {"NSStringFormatSpecTypeKey": "NSStringPluralRuleType", "NSStringFormatValueTypeKey": "lld"}
            spec.update({name: form["stringUnit"]["value"] for name, form in forms.items()})
            plural[key] = {"NSStringLocalizedFormatKey": "%#@n@", "n": spec}
    with open(folder + "/Localizable.strings", "w", encoding="utf-8") as f:
        for key, value in plain.items():
            f.write('"%s" = "%s";\n' % (esc(key), esc(value)))
    with open(folder + "/Localizable.stringsdict", "wb") as f:
        plistlib.dump(plural, f)
PY
cp App/Resources/en.lproj/InfoPlist.strings "$OUT/Contents/Resources/en.lproj/"

# Now Playing helper: bundled, never linked.
mkdir -p "$OUT/Contents/Resources/MediaRemote"
cp build/adapter/mediaremote-adapter.pl "$OUT/Contents/Resources/MediaRemote/"
cp -R build/adapter/MediaRemoteAdapter.framework "$OUT/Contents/Resources/MediaRemote/"
cp App/Resources/ThirdPartyLicenses.txt "$OUT/Contents/Resources/"

# App icon from the generated asset catalog.
ICONSET="build/dev/AppIcon.iconset"
rm -rf "$ICONSET" && mkdir -p "$ICONSET"
cp App/Resources/Assets.xcassets/AppIcon.appiconset/icon_*.png "$ICONSET/"
iconutil -c icns "$ICONSET" -o "$OUT/Contents/Resources/AppIcon.icns"

# A fixed requirement (not the changing code hash) keeps the Accessibility permission and
# Keychain access valid across rebuilds.
codesign --force --deep --sign - -r="designated => identifier \"${BUNDLE_ID}\"" --entitlements Config/App.entitlements "$OUT" >/dev/null 2>&1
echo "$OUT"
