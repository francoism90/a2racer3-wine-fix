# Europe Racing – Wine/Bottles fixes

Fixes for running Davilex Europe Racing (2001) in Bottles (Flatpak) with a recent Wine runner. Tested with the 1.3 patch and soda-11.0-10.

## Requirements

- [Bottles](https://usebottles.com) (Flatpak) with a **32-bit** bottle
- The MangoHud Flatpak extension: `flatpak install flathub org.freedesktop.Platform.VulkanLayer.MangoHud`
- `winetricks` and `cabextract`

## Install

1. In Bottles, create a bottle with environment Gaming and Architecture **32-bit** (under Advanced).
2. Install the game in it and apply the 1.3 patch. For a no-CD setup, copy a no-CD `spel.exe` into `Europe Racing/game/`.
3. Close the game and Bottles.
4. Clone this repo, go to the `europe-racing` folder and run:

   ```sh
   ./install.sh EUR            # your bottle folder name
   ./install.sh --opengl EUR   # use OpenGL instead of Vulkan
   ```

5. Start `ER.EXE` from Bottles.

The script is safe to run again.

## What it fixes

**"OLE error 80040154" when the menu starts.** The menu (`Menu/GameMenu.dat`) embeds the Windows Media Player 6.4 ActiveX control, which Wine doesn't have. The script runs `winetricks wmp9` to register it. This only works in a 32-bit bottle.

**"OLE error 80040152" after installing WMP 9.** WMP 9 registers the control, but its `wmpdxm.dll` is only a wrapper that loads `msdxm.ocx`, which WMP 9 doesn't include. The script also runs `winetricks msdxmocx`. winetricks leaves the bottle on Windows 10, so the script sets it back to Windows XP.

**Race crashes or shows a white screen.** `spel.exe` creates DirectDraw surfaces in a loop until it runs out of video memory and stores them in a fixed-size list. Wine reports gigabytes of video memory, so the list overflows and the game crashes. The script sets `VideoMemorySize=64` (MB) in `HKCU\Software\Wine\Direct3D`.

**Speedometer over 300 km/h and confused AI.** The game breaks at high frame rates. The script turns on MangoHud with a 30 FPS cap (no overlay) and sets `WINE_CPU_TOPOLOGY=1:0` so the game runs on one CPU core.

**Renderer.** The script sets the Vulkan renderer, which works best. If you see a white screen or the game won't start, run the script with `--opengl`, or switch to OpenGL in Bottles (Settings → Graphics).

## Undo

- WMP: there's no uninstaller. Create a new bottle.
- Video memory: `wine reg delete 'HKCU\Software\Wine\Direct3D' /v VideoMemorySize` in the bottle.
- FPS cap, CPU core and renderer: change them in Bottles (Settings → Performance, Environment Variables, Graphics).

## Troubleshooting

- The game writes `game/debug.txt`. "EuropeRacer CD-ROM niet gevonden" means the no-CD `spel.exe` isn't in place.
- The menu logs errors to `Menu/GameMenu.log`.
- If the menu or game hangs, close Bottles and run `pkill -f 'ER.EXE|Gamemenu.dat|spel.exe'`.

## Notes

No game files are included. You need your own copy of the game.
