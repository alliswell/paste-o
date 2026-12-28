#!/bin/bash
# Builds dist/Paste-O.app
set -euo pipefail
cd "$(dirname "$0")/.."

swift build -c release
app=dist/Paste-O.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$(swift build -c release --show-bin-path)/PasteO" "$app/Contents/MacOS/"
cp Resources/Info.plist "$app/Contents/"

iconset=$(mktemp -d)/AppIcon.iconset
mkdir "$iconset"
for size in 16 32 128 256 512; do
  sips -z $size $size Resources/icon.png --out "$iconset/icon_${size}x${size}.png" >/dev/null
  sips -z $((size * 2)) $((size * 2)) Resources/icon.png --out "$iconset/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$iconset" -o "$app/Contents/Resources/AppIcon.icns"

codesign --force --sign "${SIGN_IDENTITY:--}" "$app"
echo "Built $app"
