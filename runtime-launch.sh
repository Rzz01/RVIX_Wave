#!/bin/sh
# Called by Halfwave's unchanged play-main-mac.sh after it sets the game profile.
set -eu
export DYLD_FALLBACK_LIBRARY_PATH="$HALFWAVE_WINE/lib:/usr/lib"
exec "$HALFWAVE_WINE/bin/wine" "$HALFWAVE_ENGINE" "$@"
