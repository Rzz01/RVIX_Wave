#!/bin/sh
set -eu
export PATH=/usr/bin:/bin:/usr/sbin:/sbin

usage() {
    echo 'Usage: preflight.sh [--game <directory>] [--launch|--version|--gpu-check]'
    echo '       preflight.sh --import-gptk <Apple toolkit .dmg>'
}
bad_args() { usage >&2; exit 2; }

game=
image=
action=check
while [ "$#" -gt 0 ]; do
    case "$1" in
        --game|--import-gptk)
            [ "$#" -ge 2 ] && [ -n "$2" ] || bad_args
            case "$1" in
                --game) game=$2 ;;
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
    launch) [ -n "$game" ] || bad_args ;;
    import|version|gpu-check) [ -z "$game" ] || bad_args ;;
esac
case "$game" in ''|/*) ;; *) game="$PWD/$game" ;; esac

runtime="$(CDPATH= cd -- "$(dirname "$0")" && pwd -P)/Runtime"
state="$HOME/Library/Application Support/Halfwave Launcher"
wine="$state/Runtime-0.2.0/wine"
engine="$runtime/victory.exe"
failed=0
pass() { printf 'OK  %s\n' "$*"; }
note() { printf 'INFO  %s\n' "$*"; }
fail() { printf 'MISSING  %s\n' "$*"; failed=1; }
framework_ready() {
    [ -r "$1/lib/external/D3DMetal.framework/Versions/A/D3DMetal" ] &&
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
    fail 'Rosetta 2. Install it with macOS before starting Halfwave.'
fi
if [ -x "$runtime/wine/bin/wine" ] && [ -x "$runtime/wine/bin/wineserver" ] && [ -f "$engine" ]; then
    pass 'Precompiled Halfwave and Wine are bundled.'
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
    if [ -e "$state/Runtime-0.2.0" ]; then
        mv "$state/Runtime-0.2.0" "$staging/previous-runtime"
        if ! mv "$staging/runtime" "$state/Runtime-0.2.0"; then
            mv "$staging/previous-runtime" "$state/Runtime-0.2.0"
            exit 1
        fi
    else
        mv "$staging/runtime" "$state/Runtime-0.2.0"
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
configure_wine() {
    export HOME
    export HALFWAVE_WINE="$wine" HALFWAVE_ENGINE="$engine"
    export WINEPREFIX="$state/Prefix-0.2.0" WINEDEBUG=-all ROSETTA_ADVERTISE_AVX=1
    export WINEDLLOVERRIDES='mscoree,mshtml=;winedbg.exe=d;d3d12,d3d12core,dxgi=b'
    export DYLD_FALLBACK_LIBRARY_PATH="$wine/lib:/usr/lib"
    unset VICTORY_CONFIG WINELOADER WINESERVER WINEDLLPATH DYLD_LIBRARY_PATH
    cd "$state"
}

if [ "$failed" -eq 0 ]; then
    configure_wine
    if [ "$action" = version ] || [ "$action" = gpu-check ]; then
        case "$action" in version) set -- --version ;; gpu-check) set -- gpu-check ;; esac
        exec "$HALFWAVE_WINE/bin/wine" "$HALFWAVE_ENGINE" "$@"
    fi
    if version=$("$HALFWAVE_WINE/bin/wine" "$HALFWAVE_ENGINE" --version 2>/dev/null); then
        pass "VIctory runs under bundled Wine: $version"
    else
        fail 'VIctory could not start under bundled Wine. Try the version diagnostic.'
    fi
fi

if [ -n "$game" ]; then
    if game=$(CDPATH= cd -- "$game" 2>/dev/null && pwd -P); then
        exe="$game/game_scarlett_master.exe"
        archive="$game/appdata0.rpf"
        if [ -f "$exe" ] && [ -r "$exe" ] && [ "$(LC_ALL=C head -c 2 "$exe")" = MZ ]; then
            pass 'game_scarlett_master.exe has a PE signature.'
            if [ "$failed" -eq 0 ]; then
                expected=b99f876b74d4a77f03af5f878223b27bd647b5c35a79d5decd9f716504239e93
                if details=$("$HALFWAVE_WINE/bin/wine" "$HALFWAVE_ENGINE" inspect "$(wine_path "$exe")" 2>/dev/null) &&
                    [ "$(printf '%s\n' "$details" | awk '$1 == "blake3" { print $2; exit }')" = "$expected" ]; then
                    pass 'Executable matches Xbox Series 1.0.2.1.'
                else
                    fail 'Executable could not be verified as Xbox Series 1.0.2.1.'
                fi
            else
                note 'Executable hash could not be checked until the runtime starts.'
            fi
        else
            fail 'Readable game_scarlett_master.exe with a PE signature in the game directory.'
        fi
        if [ -f "$archive" ] && [ -r "$archive" ] && [ "$(LC_ALL=C head -c 4 "$archive")" = 9FPR ]; then
            pass 'appdata0.rpf has an RPF9 header.'
        else
            fail 'Readable RPF9 appdata0.rpf beside the game executable.'
        fi
        if [ -d "$game/pack" ]; then
            pass 'pack directory'
        else
            fail 'Original pack directory in the game folder.'
        fi
    else
        fail 'The selected game directory cannot be opened.'
    fi
else
    note 'No game directory supplied. Only the runtime was checked.'
fi

[ "$failed" -eq 0 ] || exit 1
[ "$action" = launch ] || exit 0
export VICTORY_GAME_DIR="$(wine_path "$game")" VICTORY_OUTPUT=1280x720
exec "$runtime/play-main-mac.sh" "$(wine_path "$exe")" --console series-s
