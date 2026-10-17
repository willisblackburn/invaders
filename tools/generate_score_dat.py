#!/usr/bin/env python3
"""
tools/generate_score_dat.py - High Score Table Generator & Inspector for VC83 Space Invaders
Generates the initial 50-byte D:INVSCORE.DAT file seeded with WBB #1 at 10,000 points.
"""

import os
import sys
import struct
import argparse

DEFAULT_SCORES = [
    ("WBB", 10000),
    ("AAA", 9000),
    ("BBB", 8000),
    ("CCC", 7000),
    ("DDD", 6000),
    ("EEE", 5000),
    ("FFF", 4000),
    ("GGG", 3000),
    ("HHH", 2000),
    ("III", 1000),
]

def generate_score_dat(output_path):
    os.makedirs(os.path.dirname(os.path.abspath(output_path)), exist_ok=True)
    buffer = bytearray()
    for initials, score in DEFAULT_SCORES:
        # Each entry: 3 uppercase ASCII bytes + 2-byte little-endian unsigned score
        raw_initials = initials[:3].ljust(3, " ").encode("ascii")
        buffer.extend(raw_initials)
        buffer.extend(struct.pack("<H", score))

    if len(buffer) != 50:
        raise ValueError(f"Generated buffer length is {len(buffer)} bytes, expected 50.")

    with open(output_path, "wb") as f:
        f.write(buffer)
    print(f"Generated {output_path} ({len(buffer)} bytes, 10 entries)")

def inspect_score_dat(file_path):
    if not os.path.exists(file_path):
        print(f"Error: file not found: {file_path}", file=sys.stderr)
        return False

    with open(file_path, "rb") as f:
        data = f.read()

    if len(data) != 50:
        print(f"Error: file size {len(data)} bytes != 50 bytes.", file=sys.stderr)
        return False

    print(f"High Score Table: {file_path} (50 bytes)")
    print("-" * 50)
    print(f"{'Rank':<5} {'Initials':<10} {'Score':<8} {'Hex Bytes':<15}")
    print("-" * 50)

    for i in range(10):
        entry = data[i*5 : (i+1)*5]
        initials = entry[0:3].decode("ascii", errors="replace")
        score = struct.unpack("<H", entry[3:5])[0]
        hex_str = " ".join(f"{b:02X}" for b in entry)
        print(f"{i+1:<5} {initials:<10} {score:<8} {hex_str:<15}")

    print("-" * 50)
    return True

def main():
    parser = argparse.ArgumentParser(description="Generate or Inspect INVSCORE.DAT")
    parser.add_argument("-o", "--output", default="build/INVSCORE.DAT", help="Output score file path")
    parser.add_argument("-i", "--inspect", help="Inspect an existing INVSCORE.DAT file")
    args = parser.parse_args()

    if args.inspect:
        ok = inspect_score_dat(args.inspect)
        sys.exit(0 if ok else 1)

    generate_score_dat(args.output)

if __name__ == "__main__":
    main()
