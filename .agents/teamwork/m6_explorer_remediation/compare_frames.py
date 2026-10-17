#!/usr/bin/env python3
import sys
import struct
from collections import Counter

def analyze_bmp(filepath):
    print(f"\n=======================================================")
    print(f"Analyzing: {filepath}")
    print(f"=======================================================")
    with open(filepath, "rb") as f:
        header = f.read(54)
        magic, file_size, _, _, data_offset = struct.unpack("<2sIHHI", header[:14])
        h_size, width, height, planes, bpp = struct.unpack("<iiiHH", header[14:30])
        f.seek(data_offset)
        data = f.read()

    row_stride = (width * 3 + 3) & ~3
    colors = Counter()
    non_black = 0
    active_colors = Counter()
    active_non_black = 0
    
    # Check vertical bands in logical coords:
    # Screen Y: 40..439 (400 px height, 200 logical Y)
    # HUD: logical Y 0..20 -> Screen Y 40..80
    # Invaders: logical Y 30..130 -> Screen Y 100..300
    # Shields/Bunkers: logical Y 144..175 -> Screen Y 328..390
    # Tank: logical Y 184 -> Screen Y 408
    band_pixels = {
        "HUD (Y 40..80)": 0,
        "Invaders (Y 100..300)": 0,
        "Shields (Y 328..390)": 0,
        "Tank (Y 395..425)": 0,
        "Top Margin (Y 0..39)": 0,
        "Bottom Margin (Y 440..479)": 0,
    }

    for y in range(480):
        row_offset = (479 - y) * row_stride
        for x in range(720):
            b = data[row_offset + x * 3]
            g = data[row_offset + x * 3 + 1]
            r = data[row_offset + x * 3 + 2]
            c = (r, g, b)
            colors[c] += 1
            if c != (0, 0, 0):
                non_black += 1
                if 40 <= x < 680 and 40 <= y < 440:
                    active_colors[c] += 1
                    active_non_black += 1
                if 40 <= y <= 80:
                    band_pixels["HUD (Y 40..80)"] += 1
                elif 100 <= y <= 300:
                    band_pixels["Invaders (Y 100..300)"] += 1
                elif 328 <= y <= 390:
                    band_pixels["Shields (Y 328..390)"] += 1
                elif 395 <= y <= 425:
                    band_pixels["Tank (Y 395..425)"] += 1
                elif y < 40:
                    band_pixels["Top Margin (Y 0..39)"] += 1
                elif y >= 440:
                    band_pixels["Bottom Margin (Y 440..479)"] += 1

    print(f"Header: {width}x{height}, {bpp} bpp, size {file_size}")
    print(f"Total Unique Colors: {len(colors)}")
    print(f"Non-Black Pixels: {non_black} / {720*480} ({non_black*100.0/(720*480):.1f}%)")
    print(f"Active Area Non-Black: {active_non_black} / {640*400} ({active_non_black*100.0/(640*400):.1f}%)")
    print(f"Active Area Unique Colors: {len(active_colors)}")
    print(f"Top 5 Colors: {active_colors.most_common(5)}")
    print(f"Band Pixel Counts:")
    for band, count in band_pixels.items():
        print(f"  {band:<28}: {count} pixels")

analyze_bmp("/Users/wboyce/git/invaders/.agents/teamwork/m6_explorer_remediation/screenshots/frame_480.bmp")
analyze_bmp("/Users/wboyce/git/invaders/.agents/teamwork/m6_explorer_remediation/screenshots/frame_603.bmp")
