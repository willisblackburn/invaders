#!/usr/bin/env python3
"""
tools/generate_score_dat.py - High Score Table Generator & Inspector for VC83 Space Invaders

Generates the initial 50-byte D:INVSCORE.DAT file seeded with:
  Rank 1: WBB  - 10,000 pts
  Rank 2: AAA  -  9,000 pts
  Rank 3: BBB  -  8,000 pts
  Rank 4: CCC  -  7,000 pts
  Rank 5: DDD  -  6,000 pts
  Rank 6: EEE  -  5,000 pts
  Rank 7: FFF  -  4,000 pts
  Rank 8: GGG  -  3,000 pts
  Rank 9: HHH  -  2,000 pts
  Rank 10: III -  1,000 pts

Binary format: 10 entries x 5 bytes = exactly 50 bytes.
Each entry:
  Bytes 0..2: 3 uppercase ASCII initials
  Bytes 3..4: 16-bit little-endian unsigned integer score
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
    """Generate exact 50-byte INVSCORE.DAT binary file."""
    os.makedirs(os.path.dirname(os.path.abspath(output_path)), exist_ok=True)

    buffer = bytearray()
    for rank, (initials, score) in enumerate(DEFAULT_SCORES, 1):
        if len(initials) != 3:
            raise ValueError(f"Initials '{initials}' must be exactly 3 characters.")
        if not (0 <= score <= 65535):
            raise ValueError(f"Score {score} out of 16-bit unsigned range.")

        initials_bytes = initials.encode("ascii")
        score_bytes = struct.pack("<H", score)
        buffer.extend(initials_bytes)
        buffer.extend(score_bytes)

    if len(buffer) != 50:
        raise ValueError(f"Generated buffer length is {len(buffer)} bytes, expected 50.")

    with open(output_path, "wb") as f:
        f.write(buffer)

    print(f"Generated {output_path} ({len(buffer)} bytes)")

def inspect_score_dat(file_path):
    """Inspect and display contents of an INVSCORE.DAT file."""
    if not os.path.exists(file_path):
        print(f"Error: file not found: {file_path}", file=sys.stderr)
        return False

    with open(file_path, "rb") as f:
        data = f.read()

    if len(data) != 50:
        print(f"Error: file size {len(data)} bytes != 50 bytes.", file=sys.stderr)
        return False

    print(f"High Score Table: {file_path} (50 bytes)")
    print("-" * 45)
    print(f"{'Rank':<5} {'Initials':<10} {'Score':<8} {'Hex Bytes':<15}")
    print("-" * 45)

    for i in range(10):
        entry = data[i*5 : (i+1)*5]
        initials = entry[0:3].decode("ascii", errors="replace")
        score = struct.unpack("<H", entry[3:5])[0]
        hex_str = " ".join(f"{b:02X}" for b in entry)
        print(f"{i+1:<5} {initials:<10} {score:<8} {hex_str:<15}")

    print("-" * 45)
    return True

def main():
    parser = argparse.ArgumentParser(description="Generate or Inspect INVSCORE.DAT for VC83 Space Invaders")
    parser.add_argument("-o", "--output", help="Output file path (default: build/INVSCORE.DAT)", default="build/INVSCORE.DAT")
    parser.add_argument("-i", "--inspect", help="Inspect an existing INVSCORE.DAT file")

    args = parser.parse_args()

    if args.inspect:
        ok = inspect_score_dat(args.inspect)
        sys.exit(0 if ok else 1)

    generate_score_dat(args.output)
    inspect_score_dat(args.output)

if __name__ == "__main__":
    main()
