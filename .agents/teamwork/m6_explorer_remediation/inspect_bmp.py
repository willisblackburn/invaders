#!/usr/bin/env python3
import sys
import struct
from collections import Counter

bmp_path = "/Users/wboyce/git/invaders/.agents/teamwork/m6_explorer_remediation/screenshots/frame_479.bmp"

with open(bmp_path, "rb") as f:
    header = f.read(54)
    magic, file_size, _, _, data_offset = struct.unpack("<2sIHHI", header[:14])
    h_size, width, height, planes, bpp = struct.unpack("<iiiHH", header[14:30])
    
    print(f"BMP Header: magic={magic}, size={file_size}, dim={width}x{height}, bpp={bpp}")
    
    f.seek(data_offset)
    data = f.read()

# Analyze colors
row_stride = (width * 3 + 3) & ~3
colors = Counter()
non_black_pixels = 0
active_area_colors = Counter()
active_area_non_black = 0

# Display is 720x480. Active area: X:40..679, Y:40..439
# Note: BMP is bottom-up: y=0 is bottom row (row 0 in file), y=479 is top row (row 479 in file)
for y in range(480):
    row_offset = (479 - y) * row_stride
    for x in range(720):
        b = data[row_offset + x * 3]
        g = data[row_offset + x * 3 + 1]
        r = data[row_offset + x * 3 + 2]
        color = (r, g, b)
        colors[color] += 1
        if color != (0, 0, 0):
            non_black_pixels += 1
            if 40 <= x < 680 and 40 <= y < 440:
                active_area_colors[color] += 1
                active_area_non_black += 1

print(f"Total pixels: {720*480}")
print(f"Total unique colors: {len(colors)}")
print(f"Top 10 colors: {colors.most_common(10)}")
print(f"Non-black pixels: {non_black_pixels}")
print(f"Active area unique colors: {len(active_area_colors)}")
print(f"Active area non-black pixels: {active_area_non_black}")
print(f"Active area top colors: {active_area_colors.most_common(10)}")
