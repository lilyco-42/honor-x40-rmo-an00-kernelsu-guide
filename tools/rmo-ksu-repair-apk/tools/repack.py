#!/usr/bin/env python3
"""Recreate the RMO 5.4.295 fd-wrapper hotfix from the original module.

Usage:
    python tools/repack.py [original.ko] [output.ko]

Standard library only. No device or network access is needed.
"""
import hashlib
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
src = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "assets" / "kernelsu-original.ko"
dst = Path(sys.argv[2]) if len(sys.argv) > 2 else ROOT / "build" / "rebuilt-kernelsu.ko"

ORIGINAL_SHA256 = "6d52e13017a60461950dc599d8a0a26461880ccfe8ef44697b6944c67fb2d0a3"
FIXED_SHA256 = "d3a664461c08a6fc3cd07ac58b35b6e816c2eff0b6237fab1237c401e08a2ad6"
PATCH_OFFSET = 0xCAD8  # ELF .text file offset 0x7000 + function offset 0x5AD8

data = bytearray(src.read_bytes())
before = hashlib.sha256(data).hexdigest()
if before != ORIGINAL_SHA256:
    raise SystemExit(f"unexpected original hash: {before}")

old = bytes.fromhex("e8be00f9")  # str x8, [x23, #0x178]  (lands in i_flctx)
new = bytes.fromhex("e8ba00f9")  # str x8, [x23, #0x170]  (real i_fop offset)
if bytes(data[PATCH_OFFSET:PATCH_OFFSET + 4]) != old:
    raise SystemExit("original instruction bytes do not match")
data[PATCH_OFFSET:PATCH_OFFSET + 4] = new
after = hashlib.sha256(data).hexdigest()
if after != FIXED_SHA256:
    raise SystemExit(f"unexpected rebuilt hash: {after}")

dst.parent.mkdir(parents=True, exist_ok=True)
dst.write_bytes(data)
print(f"built {dst}")
print(f"sha256 {after}")
