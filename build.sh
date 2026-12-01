#!/bin/sh
set -eu

if [ "$#" -ne 1 ]; then
    echo "Usage: build.sh <output.app>" >&2
    exit 2
fi
root=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
app=$1
icon_work=$(mktemp -d)
trap 'rm -rf "$icon_work"' EXIT
iconset="$icon_work/AppIcon.iconset"
mkdir -p "$iconset" "$app/Contents/MacOS" "$app/Contents/Resources"

for size in 16 32 128 256 512; do
    /usr/bin/sips -z "$size" "$size" "$root/AppIcon.png" \
        --out "$iconset/icon_${size}x${size}.png" >/dev/null
    double=$((size * 2))
    /usr/bin/sips -z "$double" "$double" "$root/AppIcon.png" \
        --out "$iconset/icon_${size}x${size}@2x.png" >/dev/null
done
/usr/bin/iconutil -c icns "$iconset" -o "$app/Contents/Resources/AppIcon.icns"

cp "$root/Info.plist" "$app/Contents/Info.plist"
cp "$root/preflight.sh" "$app/Contents/Resources/preflight.sh"
/usr/bin/xcrun swiftc -swift-version 6 -target arm64-apple-macos15.0 -O "$root/main.swift" \
    -o "$app/Contents/MacOS/HalfwaveLauncher"
/usr/bin/codesign --force --sign - "$app"
