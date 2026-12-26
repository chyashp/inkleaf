#!/bin/bash
# ./build.sh           build build/Inkleaf.app
# ./build.sh install   build, then copy to /Applications (or ~/Applications)
# ./build.sh clean     remove build output
set -euo pipefail
cd "$(dirname "$0")"

BUNDLE_ID=local.inkleaf.reader
APP=build/Inkleaf.app

if [ "${1:-}" = clean ]; then rm -rf build; exit 0; fi

rm -rf "$APP" build/AppIcon.iconset
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" build/module-cache

# Universal binary: Apple silicon and Intel.
for arch in arm64 x86_64; do
  swiftc -O -target $arch-apple-macos13.0 -module-cache-path build/module-cache \
    -parse-as-library Sources/*.swift -o "build/Inkleaf-$arch"
done
lipo -create build/Inkleaf-arm64 build/Inkleaf-x86_64 -output "$APP/Contents/MacOS/Inkleaf"

cp Info.plist "$APP/Contents/Info.plist"
cp Resources/index.html Resources/style.css Resources/render.js "$APP/Contents/Resources/"
cp Resources/vendor/* LICENSE "$APP/Contents/Resources/"

swiftc -module-cache-path build/module-cache scripts/make_icon.swift -o build/make_icon
build/make_icon build/AppIcon.iconset
iconutil -c icns build/AppIcon.iconset -o "$APP/Contents/Resources/AppIcon.icns"

plutil -lint -s "$APP/Contents/Info.plist"
codesign --force --sign - "$APP"
codesign --verify --strict "$APP"
echo "Built $PWD/$APP"

if [ "${1:-}" = install ]; then
  DEST=/Applications
  [ -w "$DEST" ] || DEST="$HOME/Applications"
  mkdir -p "$DEST"
  TARGET="$DEST/Inkleaf.app"
  if [ -e "$TARGET" ]; then
    existing=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$TARGET/Contents/Info.plist" 2>/dev/null || true)
    if [ "$existing" != "$BUNDLE_ID" ]; then
      echo "Refusing to overwrite unrelated app at $TARGET" >&2
      exit 1
    fi
    rm -rf "$TARGET"
  fi
  ditto "$APP" "$TARGET"
  echo "Installed $TARGET"
fi
