#!/bin/sh
set -eu
export PATH=/usr/bin:/bin:/usr/sbin:/sbin

usage() {
    echo 'Usage: preflight.sh [--title <PE executable>] [--launch|--version|--gpu-check]'
    echo '       preflight.sh --import-gptk <Apple toolkit .dmg>'
}
bad_args() { usage >&2; exit 2; }

title=
image=
action=check
while [ "$#" -gt 0 ]; do
    case "$1" in
        --title|--import-gptk)
            [ "$#" -ge 2 ] && [ -n "$2" ] || bad_args
            case "$1" in
                --title) title=$2 ;;
                --import-gptk) [ "$action" = check ] || bad_args; action=import; image=$2 ;;
            esac
            shift 2 ;;
        --launch|--version|--gpu-check)
            [ "$action" = check ] || bad_args
            action=${1#--}; shift ;;
        -h|--help) usage; exit 0 ;;
        *) bad_args ;;
    esac
done
case "$action" in
    launch) [ -n "$title" ] || bad_args ;;
    import|version|gpu-check) [ -z "$title" ] || bad_args ;;
esac
if [ -n "$title" ] && [ -f "$title" ]; then
    title="$(CDPATH= cd -- "$(dirname "$title")" && pwd -P)/$(basename "$title")"
fi

runtime="$(CDPATH= cd -- "$(dirname "$0")" && pwd -P)/Runtime"
state="$HOME/Library/Application Support/Halfwave Launcher"
wine="$state/Runtime-MacBox/wine"
engine="$runtime/gdk-run.exe"
failed=0
pass() { printf 'OK  %s\n' "$*"; }
note() { printf 'INFO  %s\n' "$*"; }
fail() { printf 'MISSING  %s\n' "$*"; failed=1; }
toolkit_resources() { printf '%s/lib/external/D3DMetal.framework/Versions/A/Resources' "$1"; }
framework_ready() {
    [ -r "$1/lib/external/D3DMetal.framework/Versions/A/D3DMetal" ] &&
        [ -r "$(toolkit_resources "$1")/libmetalirconverter.dylib" ] &&
        [ -r "$1/lib/wine/x86_64-windows/d3d12.dll" ]
}

if [ "$(uname -s)" != Darwin ] || [ "$(sysctl -n hw.optional.arm64 2>/dev/null || true)" != 1 ]; then
    fail 'Apple Silicon macOS is required.'
    exit 1
fi
pass 'Apple Silicon Mac'
macos=$(sw_vers -productVersion)
if ! printf '%s\n' "$macos" | awk -F. '($1 > 27 || ($1 == 27 && $2 >= 2)) { supported = 1 } END { exit !supported }'; then
    fail 'This precompiled Wine build requires macOS 27.2 or newer.'
    exit 1
fi
if /usr/bin/arch -x86_64 /usr/bin/true 2>/dev/null; then
    pass 'Rosetta 2'
else
    fail 'Rosetta 2. Install it with macOS before starting RVIX wave.'
fi
if [ -x "$runtime/wine/bin/wine" ] && [ -x "$runtime/wine/bin/wineserver" ] && [ -f "$engine" ] &&
    [ -f "$runtime/metal/x86_64-windows/macbox_metal.dll" ] &&
    [ -f "$runtime/metal/x86_64-unix/macbox_metal.so" ] &&
    [ -r "$runtime/macbox-defaults.sh" ]; then
    pass 'Precompiled MacBox GDK and Wine are bundled.'
else
    fail 'The app bundle is missing the precompiled runtime.'
fi

import_toolkit() (
    set -eu
    [ -f "$image" ] && [ -r "$image" ] || { fail 'Select an Apple Game Porting Toolkit disk image.'; exit 1; }
    if framework_ready "$wine"; then
        pass 'Apple D3DMetal is already installed locally.'
        exit 0
    fi

    mkdir -p "$state"
    staging=$(mktemp -d "$state/.runtime-import.XXXXXX")
    outer="$staging/outer"
    inner="$staging/inner"
    lock="$state/.runtime-import-lock"
    outer_mounted=0
    inner_mounted=0
    locked=0
    cleanup() {
        detached=1
        [ "$inner_mounted" = 0 ] || hdiutil detach -quiet "$inner" || detached=0
        [ "$outer_mounted" = 0 ] || hdiutil detach -quiet "$outer" || detached=0
        [ "$locked" = 0 ] || rmdir "$lock" || true
        [ "$detached" = 0 ] || rm -rf "$staging"
    }
    trap cleanup EXIT
    if mkdir "$lock" 2>/dev/null; then
        locked=1
    else
        fail 'Another toolkit import is still running.'
        exit 1
    fi
    if framework_ready "$wine"; then
        pass 'Apple D3DMetal is already installed locally.'
        exit 0
    fi
    mkdir "$outer" "$inner"
    hdiutil attach -quiet -nobrowse -readonly -mountpoint "$outer" "$image"
    outer_mounted=1
    set -- "$outer"/Evaluation*.dmg
    if [ ! -f "$1" ]; then
        fail 'This disk image does not contain Apple’s Evaluation environment.'
        exit 1
    fi
    hdiutil attach -quiet -nobrowse -readonly -mountpoint "$inner" "$1"
    inner_mounted=1
    if ! framework_ready "$inner/redist"; then
        fail 'Apple D3DMetal files are missing from the selected toolkit.'
        exit 1
    fi

    ditto "$runtime/wine" "$staging/runtime/wine"
    ditto "$inner/redist/lib" "$staging/runtime/wine/lib"
    framework_ready "$staging/runtime/wine"
    # Commit only a fully prepared runtime. The game prefix and saves live separately.
    if [ -e "$state/Runtime-MacBox" ]; then
        mv "$state/Runtime-MacBox" "$staging/previous-runtime"
        if ! mv "$staging/runtime" "$state/Runtime-MacBox"; then
            mv "$staging/previous-runtime" "$state/Runtime-MacBox"
            exit 1
        fi
    else
        mv "$staging/runtime" "$state/Runtime-MacBox"
    fi
    pass 'Apple D3DMetal was imported from the selected local disk image.'
)

if [ "$action" = import ]; then
    [ "$failed" -eq 0 ] || exit 1
    import_toolkit
    exit
fi
if framework_ready "$wine" && [ -x "$wine/bin/wine" ]; then
    pass 'Apple D3DMetal is installed locally.'
else
    fail 'Import the Apple Game Porting Toolkit disk image in the app.'
fi

wine_path() { printf 'Z:%s' "$(printf '%s' "$1" | tr '/' '\\')"; }
# The pinned upstream presets call d for defaults. All names and values come from the packaged script.
d() { printenv "$1" >/dev/null 2>&1 || export "$1=$2"; }
configure_wine() {
    export HOME
    export WINEPREFIX="$state/Prefix-MacBox" WINEDEBUG=-all ROSETTA_ADVERTISE_AVX=1
    export WINEDLLOVERRIDES='mscoree,mshtml=;winedbg.exe=d;d3d12,d3d12core,dxgi=b'
    export DYLD_FALLBACK_LIBRARY_PATH="$wine/lib:/usr/lib"
    unset MACBOX_CONFIG MACBOX_GAME_DIR WINELOADER WINESERVER DYLD_LIBRARY_PATH
    export MACBOX_GPU=metal WINEMSYNC=1
    export WINEDLLPATH="$runtime/metal"
    export MACBOX_METAL_DLL="$(wine_path "$runtime/metal/x86_64-windows/macbox_metal.dll")"
    export MACBOX_MSC_LIB="$(toolkit_resources "$wine")/libmetalirconverter.dylib"
    export MACBOX_METAL_CACHE="$state/MetalCache-MacBox"
    export MACBOX_CACHE_DIR="$(wine_path "$state/Cache-MacBox")"
    export MACBOX_DATA_DIR="$(wine_path "$state/Data-MacBox")"
    . "$runtime/macbox-defaults.sh"
    cd "$state"
}

if [ "$failed" -eq 0 ]; then
    configure_wine
    if [ "$action" = version ] || [ "$action" = gpu-check ]; then
        case "$action" in version) set -- --version ;; gpu-check) set -- gpu-check ;; esac
        exec "$wine/bin/wine" "$engine" "$@"
    fi
    if version=$("$wine/bin/wine" "$engine" --version 2>/dev/null); then
        pass "MacBox GDK runs under bundled Wine: $version"
    else
        fail 'MacBox GDK could not start under bundled Wine. Try the version diagnostic.'
    fi
fi

if [ -n "$title" ]; then
    if [ ! -f "$title" ] || [ ! -r "$title" ]; then
        fail 'Select a readable local title executable.'
    elif [ "$failed" -eq 0 ]; then
        if details=$("$wine/bin/wine" "$engine" inspect "$(wine_path "$title")" 2>/dev/null) &&
            printf '%s\n' "$details" | awk '$1 == "kind" && $2 == "exe" { found = 1 } END { exit !found }'; then
            pass 'MacBox recognizes the selected AMD64 PE executable.'
            note 'File validation does not establish title compatibility.'
        else
            fail 'MacBox could not inspect the selected AMD64 PE executable.'
        fi
    fi
else
    note 'No title executable supplied. Only the runtime was checked.'
fi

[ "$failed" -eq 0 ] || exit 1
[ "$action" = launch ] || exit 0
export MACBOX_GAME_DIR="$(wine_path "$(dirname "$title")")"
exec "$wine/bin/wine" "$engine" run --execute "$(wine_path "$title")" --console series-s
