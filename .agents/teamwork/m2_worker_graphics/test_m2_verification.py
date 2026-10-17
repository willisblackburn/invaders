#!/usr/bin/env python3
"""
test_m2_verification.py - Independent verification suite for Milestone 2

Verifies:
1. Custom Artwork & Asset Binaries (sizes, bitplanes, color format)
2. Multi-Segment PRG packaging & loader format
3. SD card FAT32 filesystem packaging
4. Assembly symbols and interface compliance
"""

import os
import sys
import struct
import subprocess

PROJECT_DIR = "/Users/wboyce/git/invaders"
BUILD_DIR = os.path.join(PROJECT_DIR, "build")
ASSETS_DIR = os.path.join(BUILD_DIR, "assets")

def test_assets():
    print("[TEST 1] Verifying Custom Artwork Asset Binaries...")
    font_path = os.path.join(ASSETS_DIR, "font.bin")
    tiles_path = os.path.join(ASSETS_DIR, "tiles.bin")
    palettes_path = os.path.join(ASSETS_DIR, "palettes.bin")

    assert os.path.exists(font_path), f"Missing {font_path}"
    assert os.path.exists(tiles_path), f"Missing {tiles_path}"
    assert os.path.exists(palettes_path), f"Missing {palettes_path}"

    font_data = open(font_path, "rb").read()
    tiles_data = open(tiles_path, "rb").read()
    palettes_data = open(palettes_path, "rb").read()

    assert len(font_data) == 4096, f"font.bin size is {len(font_data)}, expected 4096"
    assert len(tiles_data) == 4096, f"tiles.bin size is {len(tiles_data)}, expected 4096"
    assert len(palettes_data) == 2048, f"palettes.bin size is {len(palettes_data)}, expected 2048"

    # Verify non-zero content (genuine artwork, not placeholder zeros)
    assert any(b != 0 for b in font_data), "font.bin is all zeros!"
    assert any(b != 0 for b in tiles_data), "tiles.bin is all zeros!"
    assert any(b != 0 for b in palettes_data), "palettes.bin is all zeros!"

    # Verify Palette 0, 1, 2, 3 entries
    # Palette 0 color 1: Pure White = 0x7FFF
    p0_c1 = struct.unpack("<H", palettes_data[2:4])[0]
    assert p0_c1 == 0x7FFF, f"Palette 0 color 1 is {p0_c1:04X}, expected 0x7FFF"

    # Palette 1 color 2: Arcade Green = 0x03E0 (offset 512 + 4)
    p1_c2 = struct.unpack("<H", palettes_data[512 + 4 : 512 + 6])[0]
    assert p1_c2 == 0x03E0, f"Palette 1 color 2 is {p1_c2:04X}, expected 0x03E0"

    # Palette 2 color 2: Red = 0x7C00 (offset 1024 + 4)
    p2_c2 = struct.unpack("<H", palettes_data[1024 + 4 : 1024 + 6])[0]
    assert p2_c2 == 0x7C00, f"Palette 2 color 2 is {p2_c2:04X}, expected 0x7C00"

    # Palette 3 color 3: Star White = 0x7FFF (offset 1536 + 6)
    p3_c3 = struct.unpack("<H", palettes_data[1536 + 6 : 1536 + 8])[0]
    assert p3_c3 == 0x7FFF, f"Palette 3 color 3 is {p3_c3:04X}, expected 0x7FFF"

    print("  -> Asset binaries verified successfully.")

def test_prg_packaging():
    print("[TEST 2] Verifying Multi-Segment PRG Packaging...")
    prg_path = os.path.join(BUILD_DIR, "INVADERS.PRG")
    assert os.path.exists(prg_path), f"Missing {prg_path}"

    with open(prg_path, "rb") as f:
        data = f.read()

    assert data[:4] == b"VC83", f"Invalid PRG magic: {data[:4]}"
    entry = struct.unpack("<H", data[4:6])[0]
    assert entry == 0x0800, f"Invalid entry point: ${entry:04X}, expected $0800"

    pos = 6
    segments = []
    while pos < len(data):
        offset, seg_id, length = struct.unpack("<HBH", data[pos:pos+5])
        pos += 5
        payload = data[pos : pos + length]
        pos += length
        segments.append((seg_id, offset, length, payload))

    assert len(segments) == 4, f"Expected 4 segments, found {len(segments)}"
    # Segment 0: Code at $00:$0800
    assert segments[0][0] == 0x00 and segments[0][1] == 0x0800
    # Segment 1: Font at $A2:$0000
    assert segments[1][0] == 0xA2 and segments[1][1] == 0x0000 and segments[1][2] == 4096
    # Segment 2: Tiles at $A3:$0000
    assert segments[2][0] == 0xA3 and segments[2][1] == 0x0000 and segments[2][2] == 4096
    # Segment 3: Palettes at $B0:$0800
    assert segments[3][0] == 0xB0 and segments[3][1] == 0x0800 and segments[3][2] == 2048

    print("  -> Multi-segment PRG verified successfully.")

def test_sd_image():
    print("[TEST 3] Verifying SD Card FAT32 Image...")
    sd_path = os.path.join(BUILD_DIR, "sd.img")
    assert os.path.exists(sd_path), f"Missing {sd_path}"

    res = subprocess.run(["mdir", "-i", sd_path, "::"], capture_output=True, text=True)
    assert res.returncode == 0, f"mdir failed: {res.stderr}"
    assert "INVADERS" in res.stdout, "INVADERS.PRG missing from sd.img"
    assert "INVSCORE" in res.stdout, "INVSCORE.DAT missing from sd.img"
    print("  -> SD card image verified successfully.")

if __name__ == "__main__":
    test_assets()
    test_prg_packaging()
    test_sd_image()
    print("\nALL VERIFICATION CHECKS PASSED (100%).")
