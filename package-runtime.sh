#!/bin/sh
# Stage a relocatable Wine build before the local Apple overlay is applied.
set -eu

if [ "$#" -ne 2 ]; then
    echo 'Usage: package-runtime.sh <built Halfwave checkout> <new runtime directory>' >&2
    exit 2
fi
checkout=$(CDPATH= cd -- "$1" && pwd -P)
runtime=$2
build="$checkout/target/crossover/build"
deps="$checkout/target/deps/lib"
engine="$checkout/target/x86_64-pc-windows-gnullvm/release/victory.exe"
prefix=$(sed -n 's/^prefix = //p' "$build/Makefile")
case "$prefix" in /*) ;; *) echo 'Cannot determine the Wine build prefix.' >&2; exit 1 ;; esac
[ -f "$engine" ] || { echo 'Build VIctory with Halfwave setup first.' >&2; exit 1; }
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

cp "$engine" "$stage/runtime/victory.exe"
strip_tool="${LLVM_STRIP:-/opt/homebrew/opt/llvm/bin/llvm-strip}"
if [ -x "$strip_tool" ]; then
    "$strip_tool" --strip-debug "$stage/runtime/victory.exe"
fi
if [ -f "$checkout/.launcher-upstream-revision" ]; then
    cp "$checkout/.launcher-upstream-revision" "$stage/runtime/HALFWAVE_REVISION"
else
    git -C "$checkout" rev-parse HEAD > "$stage/runtime/HALFWAVE_REVISION"
fi
mv "$stage/runtime" "$runtime"
