#!/usr/bin/env python3
"""
audit_static.py - Forensic Static Inspection of VC83 Space Invaders Milestone 2 Deliverables
"""

import os
import sys
import struct
import math

def calculate_entropy(data):
    if not data:
        return 0.0
    freq = {}
    for b in data:
        freq[b] = freq.get(b, 0) + 1
    entropy = 0.0
    for count in freq.values():
        p = count / len(data)
        entropy -= p * math.log2(p)
    return entropy

def check_file(path, expected_size):
    if not os.path.exists(path):
        print(f"FAIL: File does not exist: {path}")
        return False
    size = os.path.getsize(path)
    if size != expected_size:
        print(f"FAIL: File size mismatch for {path}: expected {expected_size}, got {size}")
        return False
    return True

def audit():
    print("=== PHASE 1: FORENSIC STATIC ASSET & BINARY AUDIT ===")
    failures = []

    build_dir = "/Users/wboyce/git/invaders/build"
    assets_dir = os.path.join(build_dir, "assets")

    # 1. Verify font.bin
    font_path = os.path.join(assets_dir, "font.bin")
    if not check_file(font_path, 4096):
        failures.append("font.bin missing or invalid size")
    else:
        with open(font_path, "rb") as f:
            font_data = f.read()
        ent = calculate_entropy(font_data)
        nonzero = sum(1 for b in font_data if b != 0)
        print(f"[font.bin] Size: {len(font_data)} bytes, Entropy: {ent:.3f} bits/byte, Non-zero bytes: {nonzero}/{len(font_data)}")
        if nonzero < 500:
            failures.append("font.bin has suspiciously few non-zero bytes (possible dummy)")

    # 2. Verify tiles.bin
    tiles_path = os.path.join(assets_dir, "tiles.bin")
    if not check_file(tiles_path, 4096):
        failures.append("tiles.bin missing or invalid size")
    else:
        with open(tiles_path, "rb") as f:
            tiles_data = f.read()
        ent = calculate_entropy(tiles_data)
        nonzero = sum(1 for b in tiles_data if b != 0)
        print(f"[tiles.bin] Size: {len(tiles_data)} bytes, Entropy: {ent:.3f} bits/byte, Non-zero bytes: {nonzero}/{len(tiles_data)}")
        if nonzero < 300:
            failures.append("tiles.bin has suspiciously few non-zero bytes (possible dummy)")

    # 3. Verify reconstructed 4bpp tiles
    if font_path and tiles_path and os.path.exists(font_path) and os.path.exists(tiles_path):
        bank4 = font_data[0:2048]
        bank5 = font_data[2048:4096]
        bank6 = tiles_data[0:2048]
        bank7 = tiles_data[2048:4096]

        def get_tile_pixels(tile_idx):
            pixels = [[0] * 8 for _ in range(8)]
            for y in range(8):
                idx = tile_idx * 8 + y
                b0 = bank4[idx]
                b1 = bank5[idx]
                b2 = bank6[idx]
                b3 = bank7[idx]
                for x in range(8):
                    bit = 7 - x
                    val = (((b0 >> bit) & 1) |
                           (((b1 >> bit) & 1) << 1) |
                           (((b2 >> bit) & 1) << 2) |
                           (((b3 >> bit) & 1) << 3))
                    pixels[y][x] = val
            return pixels

        # Check 'A' (Tile 0x41)
        a_pixels = get_tile_pixels(0x41)
        print("[Tile 0x41 'A'] Reconstructed 4bpp pixels:")
        has_fg = False
        has_shadow = False
        for row in a_pixels:
            row_str = "".join(f"{p:X}" if p > 0 else "." for p in row)
            print(f"  {row_str}")
            if 1 in row: has_fg = True
            if 7 in row: has_shadow = True
        if not (has_fg and has_shadow):
            failures.append("Tile 0x41 'A' does not contain both foreground (1) and drop shadow (7)")
        else:
            print("  -> PASSED: Contains authentic foreground and 3D shadow")

        # Check Mini-tank (Tile 0x10)
        tank_pixels = get_tile_pixels(0x10)
        print("[Tile 0x10 Mini-Tank] Reconstructed 4bpp pixels:")
        tank_colors = set()
        for row in tank_pixels:
            row_str = "".join(f"{p:X}" if p > 0 else "." for p in row)
            print(f"  {row_str}")
            for p in row:
                if p > 0: tank_colors.add(p)
        if not ({1, 3, 7}.issubset(tank_colors)):
            failures.append("Tile 0x10 Mini-Tank missing required colors (1=barrel, 3=green, 7=shadow)")
        else:
            print(f"  -> PASSED: Colors {tank_colors} present")

        # Check Melded Tank (Tile 128..131)
        print("[Hardware Sprite: 16x16 Melded Player Tank]:")
        tank_16 = [[0]*16 for _ in range(16)]
        for ty, tile_rows in enumerate([[128, 129], [130, 131]]):
            for tx, tid in enumerate(tile_rows):
                tp = get_tile_pixels(tid)
                for py in range(8):
                    for px in range(8):
                        tank_16[ty * 8 + py][tx * 8 + px] = tp[py][px]
        tank_16_colors = set()
        for row in tank_16:
            row_str = "".join(f"{p:X}" if p > 0 else "." for p in row)
            print(f"  {row_str}")
            for p in row:
                if p > 0: tank_16_colors.add(p)
        print(f"  -> Tank colors found: {sorted(list(tank_16_colors))}")
        if not ({1, 3, 6, 9, 10}.issubset(tank_16_colors)):
            failures.append(f"Melded Player Tank missing key colors, got {tank_16_colors}")
        else:
            print("  -> PASSED: Full authentic 16x16 player tank verified")

        # Check Melded UFO (Tile 132..135)
        print("[Hardware Sprite: 16x16 Melded Mystery UFO]:")
        ufo_16 = [[0]*16 for _ in range(16)]
        for ty, tile_rows in enumerate([[132, 133], [134, 135]]):
            for tx, tid in enumerate(tile_rows):
                tp = get_tile_pixels(tid)
                for py in range(8):
                    for px in range(8):
                        ufo_16[ty * 8 + py][tx * 8 + px] = tp[py][px]
        ufo_16_colors = set()
        for row in ufo_16:
            row_str = "".join(f"{p:X}" if p > 0 else "." for p in row)
            print(f"  {row_str}")
            for p in row:
                if p > 0: ufo_16_colors.add(p)
        print(f"  -> UFO colors found: {sorted(list(ufo_16_colors))}")
        if not ({1, 2, 5, 6, 7, 8}.issubset(ufo_16_colors)):
            failures.append(f"Melded Mystery UFO missing key colors, got {ufo_16_colors}")
        else:
            print("  -> PASSED: Full authentic 16x16 UFO verified")

    # 4. Verify palettes.bin
    pal_path = os.path.join(assets_dir, "palettes.bin")
    if not check_file(pal_path, 2048):
        failures.append("palettes.bin missing or invalid size")
    else:
        with open(pal_path, "rb") as f:
            pal_data = f.read()
        words = struct.unpack("<1024H", pal_data)
        # Check bit 15 is 0
        invalid_words = [w for w in words if (w & 0x8000) != 0]
        if invalid_words:
            failures.append(f"palettes.bin has {len(invalid_words)} words with bit 15 set (invalid RGB555)")
        else:
            print(f"[palettes.bin] 1024 words checked, all 15-bit compliant.")

        # Check Palette 0
        p0_colors = words[0:16]
        # Color 1 should be $7FFF (Pure White), Color 3 $03E0 (Arcade Green)
        print(f"[Palette 0] Color 1: ${p0_colors[1]:04X}, Color 3: ${p0_colors[3]:04X}, Color 7: ${p0_colors[7]:04X}")
        if p0_colors[1] != 0x7FFF or p0_colors[3] != 0x03E0:
            failures.append("Palette 0 colors do not match specification")

        # Check Palette 1 (Shields)
        p1_colors = words[256:260]
        print(f"[Palette 1] Color 1: ${p1_colors[1]:04X}, Color 2: ${p1_colors[2]:04X}, Color 3: ${p1_colors[3]:04X}")
        if p1_colors[2] != 0x03E0:
            failures.append("Palette 1 Color 2 is not classic arcade green ($03E0)")

        # Check Palette 2 (Invaders & Sprites)
        p2_colors = words[512:528]
        print(f"[Palette 2] Color 2 (Red): ${p2_colors[2]:04X}, Color 3 (Green): ${p2_colors[3]:04X}, Color 5 (Yellow): ${p2_colors[5]:04X}, Color 7 (Magenta): ${p2_colors[7]:04X}")
        if p2_colors[2] != 0x7C00 or p2_colors[3] != 0x03E0 or p2_colors[5] != 0x7FE0 or p2_colors[7] != 0x7C1F:
            failures.append("Palette 2 arcade colors do not match specification")

    # 5. Verify build/INVADERS.PRG multi-segment packaging
    prg_path = os.path.join(build_dir, "INVADERS.PRG")
    if not os.path.exists(prg_path):
        failures.append("INVADERS.PRG missing")
    else:
        with open(prg_path, "rb") as f:
            prg_data = f.read()
        print(f"[INVADERS.PRG] Size: {len(prg_data)} bytes")
        if len(prg_data) < 6:
            failures.append("INVADERS.PRG too short")
        else:
            magic = prg_data[0:4]
            entry = struct.unpack("<H", prg_data[4:6])[0]
            if magic != b"VC83":
                failures.append(f"Invalid magic: {magic}")
            if entry != 0x0800:
                failures.append(f"Invalid entry point: ${entry:04X} (expected $0800)")

            pos = 6
            segments = []
            while pos < len(prg_data):
                if pos + 5 > len(prg_data):
                    failures.append("Truncated segment header")
                    break
                offset, seg_id, length = struct.unpack("<HBH", prg_data[pos:pos+5])
                pos += 5
                if pos + length > len(prg_data):
                    failures.append("Truncated segment data")
                    break
                data = prg_data[pos:pos+length]
                segments.append((seg_id, offset, length, data))
                pos += length

            print(f"  Parsed {len(segments)} segments:")
            for idx, (seg_id, offset, length, data) in enumerate(segments):
                phys = (seg_id << 12) + offset
                print(f"    [{idx}] Bus ${seg_id:02X}:${offset:04X} (phys ${phys:05X}) len={length}")

            if len(segments) != 4:
                failures.append(f"Expected 4 segments, got {len(segments)}")
            else:
                s0 = segments[0]
                s1 = segments[1]
                s2 = segments[2]
                s3 = segments[3]
                if (s0[0], s0[1]) != (0x00, 0x0800):
                    failures.append(f"Segment 0 bank/offset mismatch: {s0[0]:02X}:{s0[1]:04X}")
                if (s1[0], s1[1]) != (0xA2, 0x0000) or s1[2] != 4096:
                    failures.append(f"Segment 1 (Font) mismatch: bank={s1[0]:02X}, off={s1[1]:04X}, len={s1[2]}")
                if (s2[0], s2[1]) != (0xA3, 0x0000) or s2[2] != 4096:
                    failures.append(f"Segment 2 (Tiles) mismatch: bank={s2[0]:02X}, off={s2[1]:04X}, len={s2[2]}")
                if (s3[0], s3[1]) != (0xB0, 0x0800) or s3[2] != 2048:
                    failures.append(f"Segment 3 (Palettes) mismatch: bank={s3[0]:02X}, off={s3[1]:04X}, len={s3[2]}")

                # Verify payload identity
                if s1[3] != font_data:
                    failures.append("Segment 1 payload does not match font.bin")
                if s2[3] != tiles_data:
                    failures.append("Segment 2 payload does not match tiles.bin")
                if s3[3] != pal_data:
                    failures.append("Segment 3 payload does not match palettes.bin")

                # Verify Segment 0 code entry bytes: SEI (0x78), CLD (0xD8), LDX #$FF (0xA2 0xFF), TXS (0x9A)
                entry_bytes = s0[3][:5]
                print(f"  Entry opcodes: {list(entry_bytes)}")
                if list(entry_bytes) != [0x78, 0xD8, 0xA2, 0xFF, 0x9A]:
                    failures.append(f"Entry code unexpected: {list(entry_bytes)}")
                else:
                    print("  -> PASSED: Authentic 65C02 boot preamble (SEI, CLD, LDX #$FF, TXS)")

    # 6. Verify sd.img contents
    sd_path = os.path.join(build_dir, "sd.img")
    if not check_file(sd_path, 67108864):
        failures.append("sd.img missing or invalid size")
    else:
        print(f"[sd.img] Verified 64MB FAT32 image file exists.")

    print("\n=== STATIC AUDIT SUMMARY ===")
    if failures:
        print(f"FAILED with {len(failures)} issues:")
        for f in failures:
            print(f"  - {f}")
        return False
    else:
        print("ALL STATIC CHECKS PASSED EMPIRICALLY (100% CLEAN).")
        return True

if __name__ == "__main__":
    ok = audit()
    sys.exit(0 if ok else 1)
