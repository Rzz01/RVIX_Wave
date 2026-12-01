#!/bin/sh
# Check prerequisites for Halfwave without installing anything or running the game.
set -eu

usage() {
    echo 'Usage: preflight.sh --repo <Halfwave checkout> [--game <game directory>] [--launch]'
    echo 'Exit status: 0 ready, 1 missing requirements, 2 invalid arguments.'
}

argument_error() {
    usage >&2
    exit 2
}

repo=
game=
launch=0
while [ "$#" -gt 0 ]; do
    case "$1" in
        --repo|--game)
            [ "$#" -ge 2 ] && [ -n "$2" ] || argument_error
            case "$1" in --repo) repo=$2 ;; --game) game=$2 ;; esac
            shift 2 ;;
        --launch) launch=1; shift ;;
        -h|--help) usage; exit 0 ;;
        *) argument_error ;;
    esac
done
[ "$launch" -eq 0 ] || [ -n "$game" ] || argument_error

failed=0
pass() { printf 'OK  %s\n' "$*"; }
note() { printf 'INFO  %s\n' "$*"; }
fail() { printf 'MISSING  %s\n' "$*"; failed=1; }

if [ "$(uname -s)" != Darwin ] || [ "$(sysctl -n hw.optional.arm64 2>/dev/null || true)" != 1 ]; then
    fail 'Apple Silicon macOS is required.'
    exit 1
fi
pass 'Apple Silicon Mac'
if /usr/bin/arch -x86_64 /usr/bin/true 2>/dev/null; then
    pass 'Rosetta 2'
else
    fail 'Rosetta 2. Install it with macOS before starting Halfwave.'
fi

[ -n "$repo" ] || argument_error
if repo=$(CDPATH= cd -- "$repo" 2>/dev/null && pwd -P) &&
    [ -f "$repo/.victory-root" ] && [ -x "$repo/tools/macos/play-main-mac.sh" ]; then
    pass "Halfwave checkout: $repo"

    wine=${WINE:-"$repo/target/wine-cx/bin/wine"}
    if [ -z "${WINE:-}" ] && [ ! -x "$wine" ]; then
        wine="$HOME/Library/Caches/victory-macos/target/wine-cx/bin/wine"
    fi
    case "$wine" in /*) ;; *) wine="$repo/$wine" ;; esac
    if [ -f "$wine" ] && [ -x "$wine" ]; then
        pass "Patched Wine runtime: $wine"
        framework="$(dirname "$wine")/../lib/external/D3DMetal.framework"
        if [ -f "$framework/Versions/A/D3DMetal" ] && [ -r "$framework/Versions/A/D3DMetal" ]; then
            pass 'Apple D3DMetal'
        else
            fail "Apple D3DMetal in the selected Wine runtime. Run Halfwave setup with Apple's Game Porting Toolkit."
        fi
    else
        fail 'Patched Wine runtime. Run setup.sh in the Halfwave checkout.'
    fi

    export PATH="$PATH:/opt/homebrew/opt/rustup/bin:/opt/homebrew/bin:$HOME/.cargo/bin"
    if command -v cargo >/dev/null 2>&1; then
        pass 'Cargo is on PATH for the upstream development launcher.'
    else
        fail 'Cargo. The upstream development launcher builds VIctory when it starts.'
    fi
else
    fail 'Halfwave checkout. Select the repository root containing .victory-root.'
fi

if [ -n "$game" ]; then
    if game=$(CDPATH= cd -- "$game" 2>/dev/null && pwd -P); then
        exe="$game/game_scarlett_master.exe"
        archive="$game/appdata0.rpf"
        if [ -f "$exe" ] && [ -r "$exe" ] && [ "$(LC_ALL=C head -c 2 "$exe")" = MZ ]; then
            pass 'game_scarlett_master.exe has a PE signature.'
            if command -v b3sum >/dev/null 2>&1; then
                expected=b99f876b74d4a77f03af5f878223b27bd647b5c35a79d5decd9f716504239e93
                if digest=$(b3sum < "$exe") && [ "${digest%% *}" = "$expected" ]; then
                    pass 'Executable matches Xbox Series 1.0.2.1.'
                else
                    fail 'Executable does not match the supported Xbox Series 1.0.2.1 hash.'
                fi
            else
                fail 'b3sum is needed to verify the Xbox Series 1.0.2.1 executable. Install b3sum, then check again.'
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
[ "$launch" -eq 1 ] || exit 0

# Wine maps the Mac filesystem under Z:. Keep spaces in paths intact.
wine_path() { printf 'Z:%s' "$(printf '%s' "$1" | tr '/' '\\')"; }
export WINE="$wine"
export VICTORY_GAME_DIR="$(wine_path "$game")"
export VICTORY_OUTPUT=1280x720
cd "$repo"
exec "$repo/tools/macos/play-main-mac.sh" "$(wine_path "$exe")" --console series-s
