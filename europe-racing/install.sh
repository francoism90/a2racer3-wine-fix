#!/usr/bin/env bash
# Apply the Europe Racing Wine fixes to a Bottles bottle.
# Usage: ./install.sh [--opengl] <bottle-name>   (default: EUR)
#   --opengl  use the OpenGL renderer instead of Vulkan
# Close the game and Bottles before running.
set -euo pipefail

RENDERER=vulkan
while [[ "${1:-}" == --* ]]; do
    case "$1" in
        --opengl) RENDERER=gl ;;
        *) echo "Unknown option: $1. Use --opengl."; exit 1 ;;
    esac
    shift
done
BOTTLE_NAME="${1:-EUR}"
APP=com.usebottles.bottles
DATA="$HOME/.var/app/$APP/data/bottles"
BOTTLE="$DATA/bottles/$BOTTLE_NAME"

[[ -f "$BOTTLE/bottle.yml" ]] || { echo "Bottle not found: $BOTTLE. Pass the bottle folder name as the first argument."; exit 1; }
grep -q '^Arch: win32$' "$BOTTLE/bottle.yml" \
    || { echo "The bottle must be 32-bit: Windows Media Player 9 doesn't install in a 64-bit bottle. Create a new bottle with Architecture set to 32-bit."; exit 1; }
command -v winetricks >/dev/null || { echo "winetricks not found. Install it (e.g. with your package manager or Homebrew) and run again."; exit 1; }
command -v cabextract >/dev/null || { echo "cabextract not found. Install it and run again."; exit 1; }

# Find the bottle's runner and its wine binary.
RUNNER="$(sed -n 's/^Runner: //p' "$BOTTLE/bottle.yml")"
WINE=""
for p in "$DATA/runners/$RUNNER/files/bin/wine" "$DATA/runners/$RUNNER/bin/wine"; do
    [[ -x "$p" ]] && WINE="$p" && break
done
[[ -n "$WINE" ]] || { echo "Wine binary for runner '$RUNNER' not found. Check the runner in Bottles."; exit 1; }
export WINEPREFIX="$BOTTLE" WINE WINESERVER="${WINE%/wine}/wineserver" WINEDEBUG=-all

bottles() { flatpak run --command=bottles-cli "$APP" "$@" >/dev/null 2>&1 || { echo "bottles-cli $1 failed. Check that Bottles is installed and the bottle name is right."; exit 1; }; }

# 1. Menu "OLE error 80040154/80040152": the menu embeds the Windows Media Player 6.4 control.
#    wmp9 registers it, msdxmocx adds msdxm.ocx, which wmp9's wrapper (wmpdxm.dll) needs.
echo "== Installing Windows Media Player 9 and msdxm.ocx"
winetricks -q wmp9 msdxmocx

# winetricks leaves the bottle on Windows 10.
echo "== Setting Windows XP"
bottles edit -b "$BOTTLE_NAME" --win winxp

# 2. Race crash: the game creates DirectDraw surfaces until it runs out of video memory.
#    Wine reports gigabytes, so it overflows its surface list. Report 64 MB instead.
echo "== Setting VideoMemorySize=64"
"$WINE" reg add 'HKCU\Software\Wine\Direct3D' /v VideoMemorySize /t REG_SZ /d 64 /f >/dev/null
"$WINESERVER" -w

# 3. Too fast physics and confused AI: cap the frame rate and use one CPU core.
echo "== Capping FPS at 30 and limiting to one CPU core"
bottles edit -b "$BOTTLE_NAME" --params mangohud:true
bottles edit -b "$BOTTLE_NAME" --params frame_rate_limit:30
bottles edit -b "$BOTTLE_NAME" --env-var 'MANGOHUD_CONFIG=fps_limit=30,no_display'
bottles edit -b "$BOTTLE_NAME" --env-var 'WINE_CPU_TOPOLOGY=1:0'

# 4. Renderer: Vulkan works best. Use --opengl if you get a white screen.
echo "== Setting the $RENDERER renderer"
bottles edit -b "$BOTTLE_NAME" --params "renderer:$RENDERER"

echo "Done. Open Bottles and start ER.EXE."
