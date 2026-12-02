#!/bin/sh
# Stage a relocatable Wine build before the local Apple overlay is applied.
set -eu

if [ "$#" -ne 2 ]; then
    echo 'Usage: package-runtime.sh <built MacBox checkout> <new runtime directory>' >&2
    exit 2
fi
checkout=$(CDPATH= cd -- "$1" && pwd -P)
runtime=$2
root=$(CDPATH= cd -- "$(dirname "$0")" && pwd -P)
revision=$(git -C "$checkout" rev-parse HEAD)
expected_revision=$(sed -n '2p' "$root/upstream.txt")
[ "$revision" = "$expected_revision" ] || {
    echo 'The MacBox checkout must match the pinned commit in upstream.txt.' >&2; exit 1
}

build="$checkout/target/crossover/build"
deps="$checkout/target/deps/lib"
engine="$checkout/target/x86_64-pc-windows-gnullvm/release/gdk-run.exe"
bridge="$checkout/target/metal"
[ -f "$bridge/x86_64-windows/macbox_metal.dll" ] && [ -f "$bridge/x86_64-unix/macbox_metal.so" ] || {
    echo 'Build the MacBox Metal bridge with setup.sh first.' >&2; exit 1
}
prefix=$(sed -n 's/^prefix = //p' "$build/Makefile")
case "$prefix" in /*) ;; *) echo 'Cannot determine the Wine build prefix.' >&2; exit 1 ;; esac
[ -f "$engine" ] || { echo 'Build MacBox with its setup first.' >&2; exit 1; }
[ ! -e "$runtime" ] || { echo 'Use a new runtime output directory.' >&2; exit 2; }

stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
/usr/bin/arch -x86_64 /usr/bin/make -C "$build" install DESTDIR="$stage"
wine="$stage$prefix"
[ -x "$wine/bin/wine" ] && [ -x "$wine/bin/wineserver" ] && [ ! -e "$wine/lib/external/D3DMetal.framework" ]

mkdir -p "$stage/runtime/wine/bin" "$stage/runtime/wine/lib" "$stage/runtime/wine/share"
packed_wine="$stage/runtime/wine"
cp "$wine/bin/wine" "$wine/bin/wineserver" "$packed_wine/bin/"
ditto "$wine/lib/wine" "$packed_wine/lib/wine"
ditto "$wine/share/wine" "$packed_wine/share/wine"

for dependency in gmp.10 nettle.8 hogweed.6 gnutls.30 freetype.6 SDL2-2.0.0; do
    name="lib$dependency.dylib"
    lib="$packed_wine/lib/$name"
    cp -L "$deps/$name" "$lib"
    chmod u+w "$lib"
    /usr/bin/install_name_tool -id "@loader_path/$name" "$lib"
    /usr/bin/otool -L "$lib" | awk 'NR > 2 { print $1 }' | while IFS= read -r reference; do
        case "$reference" in
            */deps/lib/*.dylib|*/deps-x86/lib/*.dylib)
                /usr/bin/install_name_tool -change "$reference" "@loader_path/${reference##*/}" "$lib" ;;
        esac
    done
    /usr/bin/codesign --force --sign - "$lib"
done

cp "$engine" "$stage/runtime/gdk-run.exe"
strip_tool="${LLVM_STRIP:-/opt/homebrew/opt/llvm/bin/llvm-strip}"
if [ -x "$strip_tool" ]; then
    "$strip_tool" --strip-debug "$stage/runtime/gdk-run.exe"
fi
printf '%s\n' "$revision" > "$stage/runtime/MACBOX_REVISION"
mkdir -p "$stage/runtime/metal/x86_64-windows" "$stage/runtime/metal/x86_64-unix"
cp "$bridge/x86_64-windows/macbox_metal.dll" "$stage/runtime/metal/x86_64-windows/"
cp "$bridge/x86_64-unix/macbox_metal.so" "$stage/runtime/metal/x86_64-unix/"
# Keep the tuning values at the same revision as the bundled engine.
sed -n '/^# Generic Apple Silicon/,/^# Convert POSIX/{ /^# Convert POSIX/d; p; }' \
    "$checkout/tools/macos/run.sh" > "$stage/runtime/macbox-defaults.sh"
grep -q '^d MACBOX_DSTORAGE_WORKERS ' "$stage/runtime/macbox-defaults.sh"
mv "$stage/runtime" "$runtime"
