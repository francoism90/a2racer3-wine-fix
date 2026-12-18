# A2 Racer III Europa Tour – Wine/Bottles fixes

Fixes for running A2 Racer III Europa Tour in Bottles (Flatpak) with a recent Wine/Proton runner.

## Requirements

- [Bottles](https://usebottles.com) (Flatpak) with the game installed in a bottle
- `python3`, `curl` and `cabextract`

## Install

1. Install the game in a Bottles bottle.
2. Close the game.
3. Clone this repo, go to the `a2racer3` folder and run:

   ```sh
   ./install.sh a2riii          # your bottle name
   ./install.sh --kmh a2riii    # also show km/h on the British tour
   ./install.sh --far a2riii    # also raise the draw distance 8x
   ```

Install fan patches such as A2racer3EngelandFix **before** running the script. You don't need ar2spelfix: its loader crashes under Wine, and the script applies the same fix to `spel.dat` (see below). If you already installed it, the script patches `spel.exe` as well.

The script is safe to run again, for example after installing another tour.

## What it fixes

**No music during races.** `spel.dat` checks free memory with a signed compare. With more than 4 GB RAM, Wine reports `0xFFFFFFFF` (-1), so the game disables the music (`-1 total memory: 17000000 needed for music -> disabling music` in `debug.txt`). The script changes one byte (`jle` → `jbe`) in every `spel.dat` it finds. It saves a backup as `spel.dat.orig`.

**Tour 2 crashes when a race starts.** `debug.txt` shows "Unhandled exception". The German 1.0 build of Tour 2 (Autobahn Raser II) writes into an empty string in read-only memory (`0x4812AC`). The fan patch ar2spelfix fixes this at runtime, but its loader doesn't work under Wine. The script makes the same fix in the file: it points all 93 references to a new 64 KB writable buffer at the end of the `.data` section. Other tours are skipped.

**Car doesn't rotate in the showroom or garage, and looks dark or garbled.** `menu.exe` plays the car AVIs with the Windows Animate control, and Wine's version stalls. The script installs Microsoft's `comctl32.dll` 5.80 into `windows/syswow64`. It saves Wine's version as `comctl32.dll.wine-builtin` and sets `comctl32` to native for `menu.exe` only. Putting the DLL in the game folder does not work.

**DirectSound and DirectDraw.** Sets `dsound` and `ddraw` to Wine's built-in versions. Bottles' `cnc-ddraw` dependency (2D only) makes races crash with "Unhandled exception". Bottles' `dsound` dependency installs the native DirectX one, which works poorly with current Wine.

**km/h on the British tour (optional, `--kmh`).** The UK tour shows mph because `british=1` in `game.ini`. That same flag also sets left-hand traffic, so changing it isn't an option. `--kmh` changes one byte (`je` → `jmp`) so the speed number skips the mph conversion, and one more byte so the HUD shows the km/h label instead of mph. Tours that already show km/h are skipped.

**Longer draw distance (optional, `--far`).** The game builds its 3D view with a fixed far clip plane of 12500 units, so scenery pops in close by. `--far` changes that to 100000 in every `spel.dat`/`spel.exe` (in each place it's used). It also sets `visiblechunks=80` (default 30) in each `game.ini`, which loads more road, cars and scenery ahead. The game only reads `visiblechunks`; `viewclip` in the `etappeN.ini` files is for the track editor. If you see flickering surfaces, or the game slows down, lower `visiblechunks` (for example to 60). Don't go above about 85: the car and traffic code uses twice this value, and at 150 the game froze on Tour 1, etappe 8.

You can also set `visiblechunks` by hand: it's in the `[OPTIONS]` section of `game.ini` in each tour folder.

## Fan patches

These aren't included in this repo. The script doesn't need either of them.

- **A2racer3EngelandFix** replaces Tour 1's `spel.dat` with a 2003 rebuild of the game. Its `.ini` files contain another player's settings (no police, traffic or opponents, 999 laps), so only copy `spel.dat`. Found on [My Abandonware](https://www.myabandonware.com/game/autobahn-raser-ii-gfc).
- **ar2spelfix** fixes the Tour 2 race crash on Windows, but its loader doesn't work under Wine. The script applies the same fix. Original page: [Google Code archive](https://code.google.com/archive/p/ar2spelfix). Also on [My Abandonware](https://www.myabandonware.com/game/autobahn-raser-ii-gfc).

More background: [TopGear NL: A2 Racer op Windows 10](https://topgear.nl/autonieuws/a2-racer-op-windows-10) and [this Vogons thread](https://www.vogons.org/viewtopic.php?p=1313970).

## Undo

- Music, Tour 2 crash, km/h and draw distance: copy `spel.dat.orig` over `spel.dat`. This undoes all binary patches.
- `visiblechunks`: copy `game.ini.bak` over `game.ini`.
- Showroom: copy `windows/syswow64/comctl32.dll.wine-builtin` over `comctl32.dll`.
- Overrides: remove them in winecfg (Libraries tab, and the `menu.exe` entry on the Applications tab).

## Troubleshooting

Set `DEBUGON=1` in the `[HELPDESK]` section of `raser.ini`. The game then writes a detailed log to `debug.txt` in the tour folder.

## Notes

`comctl32.dll` isn't included in this repo. `install.sh` downloads Microsoft's `CC32inst.exe` (Common Controls 5.80 redistributable) from the same mirror `winetricks comctl32` uses, checks its SHA-256, and extracts `comcnt.dll` from it. The download is cached in `~/.cache/a2racer3-wine-fix`.

No game files are included. You need your own copy of the game.

## Credits

The fixes were found and written with [Claude Code](https://claude.com/claude-code) by reverse engineering `spel.dat`.

## License

MIT. See [LICENSE](../LICENSE).
