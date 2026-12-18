#!/usr/bin/env bash
# Apply the A2 Racer III Wine fixes to a Bottles bottle.
# Usage: ./install.sh [--kmh] [--far] <bottle-name>   (default: a2riii)
#   --kmh  show km/h instead of mph on the British tour
#   --far  raise the draw distance 8x
# Close the game before running.
set -euo pipefail

FLAGS=()
FAR=0
while [[ "${1:-}" == --* ]]; do
    case "$1" in
        --kmh) FLAGS+=(--kmh) ;;
        --far) FLAGS+=(--far); FAR=1 ;;
        *) echo "Unknown option: $1. Use --kmh or --far."; exit 1 ;;
    esac
    shift
done
BOTTLE_NAME="${1:-a2riii}"
APP=com.usebottles.bottles
DATA="$HOME/.var/app/$APP/data/bottles"
BOTTLE="$DATA/bottles/$BOTTLE_NAME"
KIT="$(cd "$(dirname "$0")" && pwd)"

[[ -f "$BOTTLE/bottle.yml" ]] || { echo "Bottle not found: $BOTTLE. Pass the bottle name as the first argument."; exit 1; }

# Find the bottle's runner and its wine binary.
RUNNER="$(sed -n 's/^Runner: //p' "$BOTTLE/bottle.yml")"
WINE=""
for p in "$DATA/runners/$RUNNER/files/bin/wine" "$DATA/runners/$RUNNER/bin/wine"; do
    [[ -x "$p" ]] && WINE="$p" && break
done
[[ -n "$WINE" ]] || { echo "Wine binary for runner '$RUNNER' not found. Check the runner in Bottles."; exit 1; }

# 1. Race music (and optional km/h, draw distance): patch every race executable in the bottle.
#    With ar2spelfix installed the real game is spel.exe and spel.dat is its loader.
echo "== Patching spel.dat / spel.exe"
find "$BOTTLE/drive_c" \( -iname spel.dat -o -iname spel.exe \) -print0 \
    | xargs -0 -r python3 -I "$KIT/files/patch_spel.py" "${FLAGS[@]}"

# Draw distance also needs more track chunks loaded (default 30).
# The car code uses 2x this value; above ~85 the game can hang on short tracks.
if (( FAR )); then
    echo "== Setting visiblechunks=80 in game.ini"
    find "$BOTTLE/drive_c" -iname game.ini -path '*Racer*' -print0 | while IFS= read -r -d '' ini; do
        [[ -f "$ini.bak" ]] || cp "$ini" "$ini.bak"
        sed -i 's/^visiblechunks=.*/visiblechunks=80/I' "$ini"
        echo "DONE $ini"
    done
fi

# 2. Showroom animation: native comctl32 5.80 in syswow64 (Wine ignores it in the game folder).
#    Downloaded from the same mirror and checksum winetricks uses, as it can't be redistributed.
echo "== Installing native comctl32"
CC32_URL="https://downloads.sourceforge.net/project/pocmin/Win%2095_98%20Controls/Win%2095_98%20Controls/CC32inst.exe"
CC32_SHA256="d68c0cca721870aed39f5f2efd80dfb74f3db66d5f9a49e7578b18279edfa4a7"
CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/a2racer3-wine-fix"
command -v cabextract >/dev/null || { echo "cabextract not found. Install it (e.g. with your package manager or Homebrew) and run again."; exit 1; }
mkdir -p "$CACHE"
if ! echo "$CC32_SHA256  $CACHE/CC32inst.exe" | sha256sum -c --status 2>/dev/null; then
    echo "Downloading CC32inst.exe"
    curl -fsSL -o "$CACHE/CC32inst.exe" "$CC32_URL"
    echo "$CC32_SHA256  $CACHE/CC32inst.exe" | sha256sum -c --status \
        || { echo "Checksum mismatch for CC32inst.exe. Delete $CACHE and run again."; exit 1; }
fi
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
cabextract -q -d "$TMP" -F comctl32.exe "$CACHE/CC32inst.exe"
python3 -I -c "import sys, zipfile; zipfile.ZipFile(sys.argv[1]).extract('x86/50ComUpd.Exe', sys.argv[2])" \
    "$TMP/comctl32.exe" "$TMP"
cabextract -q -d "$TMP" -F comcnt.dll "$TMP/x86/50ComUpd.Exe"
SYS="$BOTTLE/drive_c/windows/syswow64"
[[ -f "$SYS/comctl32.dll.wine-builtin" ]] || cp "$SYS/comctl32.dll" "$SYS/comctl32.dll.wine-builtin"
cp "$TMP/comcnt.dll" "$SYS/comctl32.dll"

# 3. DLL overrides: Wine's own dsound, native comctl32 for menu.exe only.
echo "== Importing DLL overrides"
cp "$KIT/files/overrides.reg" "$BOTTLE/drive_c/a2racer-overrides.reg"
flatpak run --env=WINEPREFIX="$BOTTLE" --env=WINEDEBUG=-all --command=bash "$APP" -c \
    "'$WINE' regedit /S 'C:\\a2racer-overrides.reg' && '${WINE%/wine}/wineserver' -w"
rm "$BOTTLE/drive_c/a2racer-overrides.reg"

echo "Done. Start the game from Bottles."
