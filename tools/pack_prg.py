#!/usr/bin/env python3
"""
tools/pack_prg.py - VC83 Multi-Segment PRG Executable Packager & Inspector

Formats an executable binary according to the VC83 OS EXEC loader specification:
  - 4 bytes magic: 'VC83' (0x56, 0x43, 0x38, 0x33)
  - 2 bytes start address (16-bit little-endian)
  - Segments (repeated until EOF):
      - 2 bytes destination offset (16-bit little-endian)
      - 1 byte  destination segment (8-bit bus segment)
      - 2 bytes payload length (16-bit little-endian)
      - N bytes payload data
"""

import sys
import os
import struct
import argparse

MAGIC = b"VC83"

def parse_int(val_str):
    """Parse integer from hex ('0x0800', '$0800') or decimal ('2048')."""
    val_str = val_str.strip()
    if val_str.startswith("$"):
        return int(val_str[1:], 16)
    elif val_str.startswith("0x") or val_str.startswith("0X"):
        return int(val_str, 16)
    else:
        return int(val_str, 0)

def parse_segment_spec(spec_str):
    """Parse 'segment:offset:file_path'."""
    parts = spec_str.split(":", 2)
    if len(parts) == 3:
        seg = parse_int(parts[0])
        off = parse_int(parts[1])
        filepath = parts[2]
        return seg, off, filepath
    raise ValueError(f"Invalid segment specification: '{spec_str}'. Expected 'SEGMENT:OFFSET:FILE'.")

def pack_prg(output_path, entry_point, segments):
    """Pack binary files into a VC83 multi-segment PRG."""
    if not (0 <= entry_point <= 0xFFFF):
        raise ValueError(f"Entry point 0x{entry_point:X} out of 16-bit range (0x0000-0xFFFF).")

    os.makedirs(os.path.dirname(os.path.abspath(output_path)), exist_ok=True)

    with open(output_path, "wb") as f_out:
        f_out.write(MAGIC)
        f_out.write(struct.pack("<H", entry_point))

        print(f"Packing VC83 PRG: {output_path}")
        print(f"  Magic:       {MAGIC.decode('ascii')}")
        print(f"  Entry Point: ${entry_point:04X}")
        print("  Segments:")

        total_bytes = 6
        for idx, (seg_id, offset, filepath) in enumerate(segments):
            if not (0 <= seg_id <= 0xFF):
                raise ValueError(f"Segment ID 0x{seg_id:X} out of 8-bit range (0x00-0xFF).")
            if not (0 <= offset <= 0xFFFF):
                raise ValueError(f"Offset 0x{offset:X} out of 16-bit range (0x0000-0xFFFF).")

            if not os.path.exists(filepath):
                raise FileNotFoundError(f"Segment data file not found: {filepath}")

            with open(filepath, "rb") as f_in:
                data = f_in.read()

            length = len(data)
            if length == 0:
                print(f"    [{idx}] Segment ${seg_id:02X}:${offset:04X}: EMPTY (skipped)")
                continue

            if length > 0xFFFF:
                raise ValueError(f"Segment data {filepath} size {length} bytes exceeds 65535 byte limit.")

            if offset + length > 0x10000:
                print(f"    WARNING: Segment ${seg_id:02X}:${offset:04X} size {length} bytes wraps past 64KB boundary!", file=sys.stderr)

            seg_hdr = struct.pack("<HBH", offset, seg_id, length)
            f_out.write(seg_hdr)
            f_out.write(data)

            total_bytes += 5 + length
            phys_addr = (seg_id << 12) + offset
            print(f"    [{idx}] Bus ${seg_id:02X}:${offset:04X} (phys ${phys_addr:05X}) len={length:5d} (${length:04X}) from {filepath}")

        print(f"Total PRG size: {total_bytes} bytes written.")

def inspect_prg(file_path):
    """Parse and inspect an existing VC83 PRG binary."""
    if not os.path.exists(file_path):
        print(f"Error: file not found: {file_path}", file=sys.stderr)
        return False

    with open(file_path, "rb") as f:
        data = f.read()

    file_len = len(data)
    print(f"Inspecting VC83 PRG: {file_path} ({file_len} bytes)")

    if file_len < 6:
        print(f"Error: file too short ({file_len} bytes, minimum header is 6 bytes).", file=sys.stderr)
        return False

    magic = data[0:4]
    if magic != MAGIC:
        print(f"Error: Invalid magic header: {magic!r} (expected {MAGIC!r})", file=sys.stderr)
        return False

    entry_point = struct.unpack("<H", data[4:6])[0]
    print(f"Magic:       {magic.decode('ascii')}")
    print(f"Entry Point: ${entry_point:04X}")

    pos = 6
    seg_idx = 0
    print("-" * 75)
    print(f"{'#':<3} {'Bus Seg:Offset':<16} {'Phys Addr':<12} {'Length':<10} {'File Range':<15}")
    print("-" * 75)

    while pos < file_len:
        if pos + 5 > file_len:
            print(f"Error: truncated segment header at file offset {pos}.", file=sys.stderr)
            return False

        offset, seg_id, length = struct.unpack("<HBH", data[pos:pos+5])
        pos += 5

        if pos + length > file_len:
            print(f"Error: truncated segment payload at file offset {pos} (expected {length} bytes, found {file_len - pos}).", file=sys.stderr)
            return False

        phys_addr = (seg_id << 12) + offset
        file_range = f"{pos}..{pos+length-1}" if length > 0 else f"{pos} (empty)"
        print(f"{seg_idx:<3} ${seg_id:02X}:${offset:04X}         ${phys_addr:05X}       {length:<10} {file_range:<15}")
        pos += length
        seg_idx += 1

    print("-" * 75)
    print(f"Validation successful: {seg_idx} segments, 100% valid OS EXEC format.")
    return True

def verify_prg(file_path):
    """Verify structure and validity of VC83 PRG file."""
    if not os.path.isfile(file_path):
        print(f"Verification FAILED: File not found: {file_path}", file=sys.stderr)
        return False

    with open(file_path, "rb") as f:
        data = f.read()

    file_len = len(data)
    if file_len < 6:
        print(f"Verification FAILED: File size {file_len} is smaller than 6-byte header", file=sys.stderr)
        return False

    magic = data[:4]
    if magic != MAGIC:
        print(f"Verification FAILED: Invalid magic {magic!r}, expected {MAGIC!r}", file=sys.stderr)
        return False

    entry = struct.unpack("<H", data[4:6])[0]
    pos = 6
    seg_count = 0
    segments_found = []

    while pos < file_len:
        if pos + 5 > file_len:
            print(f"Verification FAILED: Incomplete segment header at offset {pos}", file=sys.stderr)
            return False
        offset, seg_id, length = struct.unpack("<HBH", data[pos:pos+5])
        pos += 5

        if pos + length > file_len:
            print(f"Verification FAILED: Segment ${seg_id:02X}:${offset:04X} payload truncated (expected {length} bytes, available {file_len - pos})", file=sys.stderr)
            return False

        segments_found.append((seg_id, offset, length))
        pos += length
        seg_count += 1

    if pos != file_len:
        print(f"Verification FAILED: Trailing unparsed {file_len - pos} bytes in file", file=sys.stderr)
        return False

    print(f"[pack_prg] Verification PASSED: {file_path}")
    print(f"  Entry Point: ${entry:04X}")
    print(f"  Total Size:  {file_len} bytes")
    print(f"  Segments ({seg_count}):")
    for idx, (seg_id, offset, length) in enumerate(segments_found):
        phys = (seg_id << 12) + offset
        print(f"    [{idx}] Segment ${seg_id:02X}:${offset:04X} -> Phys ${phys:05X}, Length: {length} bytes")

    return True

def main():
    parser = argparse.ArgumentParser(description="VC83 Multi-Segment PRG Packager & Inspector")
    parser.add_argument("-o", "--output", help="Output .PRG file path")
    parser.add_argument("-e", "--entry", help="16-bit start address (e.g. 0x0800 or $0800)", default="0x0800")
    parser.add_argument("-s", "--segment", action="append", default=[], help="Segment in format 'SEGMENT:OFFSET:FILE'")
    parser.add_argument("--code", help="Shorthand for --segment 0x00:0x0800:FILE")
    parser.add_argument("--font", help="Shorthand for --segment 0xA2:0x0000:FILE")
    parser.add_argument("--tiles", help="Shorthand for --segment 0xA3:0x0000:FILE")
    parser.add_argument("--palettes", help="Shorthand for --segment 0xB0:0x0800:FILE")
    parser.add_argument("-i", "--inspect", help="Inspect an existing .PRG file")
    parser.add_argument("-v", "--verify", help="Verify structure of an existing .PRG file")

    args = parser.parse_args()

    if args.inspect:
        ok = inspect_prg(args.inspect)
        sys.exit(0 if ok else 1)

    if args.verify:
        ok = verify_prg(args.verify)
        sys.exit(0 if ok else 1)

    if not args.output:
        parser.print_help()
        sys.exit(1)

    segments = []
    if args.code:
        segments.append((0x00, 0x0800, args.code))
    if args.font:
        segments.append((0xA2, 0x0000, args.font))
    if args.tiles:
        segments.append((0xA3, 0x0000, args.tiles))
    if args.palettes:
        segments.append((0xB0, 0x0800, args.palettes))

    for s in args.segment:
        segments.append(parse_segment_spec(s))

    if not segments:
        print("Error: No segments specified. Use --segment, --code, --font, --tiles, or --palettes", file=sys.stderr)
        sys.exit(1)

    entry = parse_int(args.entry)
    pack_prg(args.output, entry, segments)

if __name__ == "__main__":
    main()
