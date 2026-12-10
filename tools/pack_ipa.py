#!/usr/bin/env python3
"""Assemble a TikTok IPA with TikTokNoBuy injected and RXTikTok/FLEX/JIREX bits removed.

Usage:
    python tools/pack_ipa.py --ipa <source.ipa> --dylib <TikTokNoBuy.dylib> --out <out.ipa>

What it does:
  1. Removes injected components from the JIREX-repacked source IPA:
       Frameworks/___RXTikTok.dylib, Frameworks/FLEXing.dylib, Frameworks/libFLEX.dylib,
       Frameworks/libsubstrate_shim.dylib, Frameworks/zxPluginsInject.dylib,
       RXTikTok.bundle, CraftedByJIREX, _CodeSignature/CodeResources
  2. Patches the main Mach-O `TikTok` stub: drops LC_LOAD_DYLIB entries of those
     libraries and adds LC_LOAD_DYLIB `@rpath/TikTokNoBuy.dylib` (in-place,
     load-command block is compacted, code offsets stay untouched).
  3. Adds Frameworks/TikTokNoBuy.dylib and writes a new IPA (unsigned; sign it
     with your own certificate, e.g. ESign / Sideloadly).
"""

import argparse
import os
import shutil
import struct
import sys
import zipfile

APP = "Payload/TikTok.app/"
STUB = APP + "TikTok"

REMOVE_FILES = {
    APP + "Frameworks/___RXTikTok.dylib",
    APP + "Frameworks/FLEXing.dylib",
    APP + "Frameworks/libFLEX.dylib",
    APP + "Frameworks/libsubstrate_shim.dylib",
    APP + "Frameworks/zxPluginsInject.dylib",
    APP + "CraftedByJIREX",
    APP + "_CodeSignature/CodeResources",
}

REMOVE_PREFIXES = (
    APP + "RXTikTok.bundle/",
)

DROP_DYLIB_NAMES = (
    "___RXTikTok.dylib",
    "FLEXing.dylib",
    "libFLEX.dylib",
)

NEW_DYLIB = "@rpath/TikTokNoBuy.dylib"

LC_LOAD_DYLIB = 0xC
LC_LOAD_WEAK_DYLIB = 0x80000018


def align8(value: int) -> int:
    return (value + 7) & ~7


def make_load_dylib_cmd(path: str) -> bytes:
    name = path.encode("utf-8") + b"\x00"
    body = 24 + len(name)
    cmdsize = align8(body)
    cmd = struct.pack("<II", LC_LOAD_DYLIB, cmdsize)
    dylib = struct.pack("<IIII", 24, 0, 0x10000, 0x10000)  # name offset, ts, cur, compat
    raw = cmd + dylib + name
    return raw + b"\x00" * (cmdsize - len(raw))


def patch_stub(data: bytes) -> bytes:
    magic = struct.unpack_from("<I", data, 0)[0]
    if magic != 0xFEEDFACF:
        raise SystemExit(f"unexpected Mach-O magic {magic:#x} (expected 64-bit LE)")
    ncmds, sizeofcmds = struct.unpack_from("<II", data, 16)
    first_section_off = 0x4000  # __TEXT.__text starts there on this stub

    kept = []
    dropped = []
    off = 32
    for _ in range(ncmds):
        cmd, cmdsize = struct.unpack_from("<II", data, off)
        if off + cmdsize > len(data):
            raise SystemExit("load commands exceed file size")
        raw = data[off:off + cmdsize]
        if cmd in (LC_LOAD_DYLIB, LC_LOAD_WEAK_DYLIB):
            name_off = struct.unpack_from("<I", data, off + 8)[0]
            name = data[off + name_off:off + cmdsize].split(b"\x00", 1)[0].decode("utf-8", "replace")
            if any(name.endswith("/" + drop) or name == drop for drop in DROP_DYLIB_NAMES):
                dropped.append(name)
            else:
                kept.append(raw)
        else:
            kept.append(raw)
        off += cmdsize

    new_cmd = make_load_dylib_cmd(NEW_DYLIB)
    kept.append(new_cmd)

    commands = b"".join(kept)
    if len(commands) > first_section_off - 32:
        raise SystemExit("load commands no longer fit before first section")

    out = bytearray(data)
    out[32:32 + len(commands)] = commands
    zero_to = min(first_section_off, len(out))
    if zero_to > 32 + len(commands):
        out[32 + len(commands):zero_to] = b"\x00" * (zero_to - 32 - len(commands))
    struct.pack_into("<II", out, 16, len(kept), len(commands))

    print(f"  stub: dropped {len(dropped)} dylibs: {', '.join(dropped)}")
    print(f"  stub: added {NEW_DYLIB} (ncmds={len(kept)}, sizeofcmds={len(commands)})")
    return bytes(out)


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--ipa", required=True)
    parser.add_argument("--dylib", required=True)
    parser.add_argument("--out", required=True)
    args = parser.parse_args()

    if not os.path.isfile(args.dylib):
        raise SystemExit(f"dylib not found: {args.dylib}")

    with open(args.dylib, "rb") as f:
        dylib_bytes = f.read()
    dylib_name = os.path.basename(args.dylib)
    if dylib_name != "TikTokNoBuy.dylib":
        print(f"warning: dylib file name is {dylib_name}, expected TikTokNoBuy.dylib")

    src = zipfile.ZipFile(args.ipa, "r")
    names = src.namelist()

    patched_stub = None
    with src.open(STUB) as f:
        patched_stub = patch_stub(f.read())

    written = 0
    with zipfile.ZipFile(args.out, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=6,
                         allowZip64=True) as dst:
        for info in src.infolist():
            name = info.filename
            if name in REMOVE_FILES or name.startswith(REMOVE_PREFIXES):
                continue
            if name == STUB:
                zi = zipfile.ZipInfo(name, date_time=info.date_time)
                zi.external_attr = info.external_attr
                zi.compress_type = zipfile.ZIP_DEFLATED
                dst.writestr(zi, patched_stub)
                written += 1
                continue
            if info.is_dir():
                zi = zipfile.ZipInfo(name, date_time=info.date_time)
                zi.external_attr = info.external_attr
                dst.writestr(zi, b"")
                continue
            zi = zipfile.ZipInfo(name, date_time=info.date_time)
            zi.external_attr = info.external_attr
            zi.compress_type = zipfile.ZIP_DEFLATED
            with src.open(info) as fsrc:
                dst.writestr(zi, fsrc.read())
            written += 1

        # inject our dylib
        target = APP + "Frameworks/" + dylib_name
        zi = zipfile.ZipInfo(target)
        zi.compress_type = zipfile.ZIP_DEFLATED
        zi.external_attr = 0o100755 << 16
        dst.writestr(zi, dylib_bytes)
        written += 1

    src.close()
    print(f"done: {args.out} ({os.path.getsize(args.out):,} bytes, {written} members)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
