#!/usr/bin/env python3
"""Patch A2 Racer III spel.dat.

Always: fix race music. The game checks free memory with a signed compare.
With more than 4 GB RAM the value is 0xFFFFFFFF (-1), so the music gets
disabled. This turns `jle` into `jbe` after `cmp [mem], 17000000`.

With --kmh: show km/h instead of mph on British tracks. The `british` flag
in game.ini also sets left-hand traffic, so this only patches the speed
number (`je` -> `jmp` before the * 0.625 mph conversion) and the unit
label (`je` -> `jmp` so the HUD draws the km/h frame instead of mph).

With --far: raise the draw distance 8x. Every projection matrix is built
with `push 12500.0` as the far clip plane; this changes it to 100000.0.
Pair it with a higher `visiblechunks` in game.ini.
"""
import os
import re
import shutil
import sys
from pathlib import Path

PATCHES = {
    # cmp dword ptr [addr], 0x01036640 ; jle -> jbe
    "music": (re.compile(rb"\x81\x3d....\x40\x66\x03\x01([\x7e\x76])", re.S), 0x76),
    # cmp [british], 0 ; je -> jmp ; ... fmul [0.625]
    "kmh": (
        re.compile(
            rb"\x83\x3d....\x00([\x74\xeb]).\x8b\x15....\x52\xe8....\x83\xc4\x04"
            rb"\x89\x45\xf8\xdb\x45\xf8\xd8\x0d",
            re.S,
        ),
        0xEB,
    ),
    # cmp [british], 0 ; je -> jmp ; HUD element 0x34 frame 1 (mph label) -> frame 0 (km/h)
    "kmh-label": (
        re.compile(rb"\x83\x3d....\x00([\x74\xeb]).\x8b\x4d\xfc\x51\x6a\x00\x6a\x00\x6a\x01\x6a", re.S),
        0xEB,
    ),
    # push <far clip plane> (12500.0f, or 25000/50000.0f from an older kit) -> push 100000.0f; every match
    "far": (re.compile(rb"\x68(\x00\x50(?:\x43\x46|\xc3\x46|\x43\x47|\xc3\x47))"), b"\x00\x50\xc3\x47"),
}

# Patches that change every match instead of exactly one.
MULTI = {"far"}


def patch(path: Path, names: list[str]) -> None:
    data = bytearray(path.read_bytes())
    todo = []
    for name in names:
        pattern, new = PATCHES[name]
        hits = list(pattern.finditer(data))
        if not hits or (len(hits) != 1 and name not in MULTI):
            print(f"SKIP {path} [{name}]: found {len(hits)} matches, expected 1")
            continue
        if isinstance(new, int):
            new = bytes([new])
        positions = [hit.start(1) for hit in hits if data[hit.start(1):hit.start(1) + len(new)] != new]
        if not positions:
            print(f"OK   {path} [{name}]: already patched")
            continue
        todo += [(name, pos, new) for pos in positions]
    if not todo:
        return
    if not os.access(path, os.W_OK):
        print(f"SKIP {path}: read-only (installer copy?)")
        return
    backup = path.with_name(path.name + ".orig")
    if not backup.exists():
        shutil.copy2(path, backup)
    for name, pos, new in todo:
        data[pos:pos + len(new)] = new
        print(f"DONE {path} [{name}]: patched offset {hex(pos)}")
    path.write_bytes(data)


if __name__ == "__main__":
    args = sys.argv[1:]
    names = ["music"]
    if "--kmh" in args:
        args.remove("--kmh")
        names += ["kmh", "kmh-label"]
    if "--far" in args:
        args.remove("--far")
        names += ["far"]
    if not args:
        sys.exit("Usage: patch_spel.py [--kmh] [--far] <spel.dat> [...]")
    for arg in args:
        patch(Path(arg), names)
