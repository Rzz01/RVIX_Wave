#!/bin/sh
set -eu

if [ "$#" -ne 2 ]; then
    echo "Usage: build.sh <MacBox runtime directory> <new output.app>" >&2
    exit 2
fi
root=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
runtime=$1
app=$2
[ ! -e "$app" ] || { echo 'Use a new app output path.' >&2; exit 2; }
[ -f "$runtime/gdk-run.exe" ] && [ -f "$runtime/macbox-defaults.sh" ] &&
    [ -f "$runtime/metal/x86_64-windows/macbox_metal.dll" ] &&
    [ -f "$runtime/metal/x86_64-unix/macbox_metal.so" ] || {
    echo 'Stage the pinned MacBox runtime with package-runtime.sh first.' >&2
    exit 1
}
[ ! -e "$runtime/wine/lib/external/D3DMetal.framework" ] || {
    echo 'The bundled Wine runtime must be staged before importing Apple files.' >&2
    exit 1
}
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
ditto "$runtime" "$app/Contents/Resources/Runtime"
/usr/bin/xcrun swiftc -swift-version 6 -target arm64-apple-macos27.2 -O "$root/main.swift" \
    -o "$app/Contents/MacOS/HalfwaveLauncher"
/usr/bin/codesign --force --sign - "$app"
