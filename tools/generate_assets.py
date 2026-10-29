#!/usr/bin/env python3
"""
tools/generate_assets.py - VC83 Invaders Custom Artwork & PNG Asset Pipeline

Reads (and seeds if missing) two 16-color indexed PNG sprite sheets:
  - assets/invaders.png (12x72 indexed PNG, Palette 2):
      Rows  0..7 : Squid Frame 0 (12x8)
      Rows  8..15: Squid Frame 1 (12x8)
      Rows 16..23: Crab Frame 0 (12x8)
      Rows 24..31: Crab Frame 1 (12x8)
      Rows 32..39: Octopus Frame 0 (12x8)
      Rows 40..47: Octopus Frame 1 (12x8)
      Rows 48..55: Invader Explosion Frame 0 (12x8)
      Rows 56..63: Invader Explosion Frame 1 (12x8)
      Rows 64..71: Invader Explosion Frame 2 (12x8)

  - assets/sprites.png (16x32 indexed PNG, Palette 3):
      Rows  0..15: Player Tank (16x16 melded sprite)
      Rows 16..31: Mystery UFO (16x16 melded sprite)

Outputs into build/assets/:
  1. font.bin (4,096 bytes)     -> Tile RAM Banks 4 & 5 ($A2:0000)
  2. tiles.bin (4,096 bytes)    -> Tile RAM Banks 6 & 7 ($A3:0000)
  3. palettes.bin (2,048 bytes) -> Palette RAM ($B0:0800)
  4. invaders_bitmaps.inc       -> Included by src/artwork.s (Palettes 2 & 3 + 4bpp invader bitmaps)
"""

import os
import sys
import zlib
import struct
import argparse

# -----------------------------------------------------------------------------
# 1. Pure-Python Indexed-Color PNG Reader & Writer (8-bit Color Type 3)
# -----------------------------------------------------------------------------
PNG_SIG = b"\x89PNG\r\n\x1a\n"

def make_chunk(chunk_type, data):
    crc = zlib.crc32(chunk_type + data) & 0xFFFFFFFF
    return struct.pack(">I", len(data)) + chunk_type + data + struct.pack(">I", crc)

def write_indexed_png(path, width, height, pixels_2d, palette_rgb888):
    """
    Writes an 8-bit indexed-color PNG (color_type=3) with a 16-color PLTE chunk
    and tRNS chunk (color 0 = transparent).
    """
    ihdr = struct.pack(">IIBBBBB", width, height, 8, 3, 0, 0, 0)
    plte = bytearray()
    for r, g, b in palette_rgb888[:16]:
        plte.extend([r & 0xFF, g & 0xFF, b & 0xFF])
    # Pad PLTE to 16 entries if fewer provided
    while len(plte) < 16 * 3:
        plte.extend([0, 0, 0])

    # tRNS: index 0 transparent (0), indices 1..15 opaque (255)
    trns = bytes([0] + [255] * 15)

    raw = bytearray()
    for y in range(height):
        raw.append(0)  # Filter type 0 (None)
        for x in range(width):
            raw.append(pixels_2d[y][x] & 0x0F)

    idat = zlib.compress(bytes(raw), 9)

    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(PNG_SIG)
        f.write(make_chunk(b"IHDR", ihdr))
        f.write(make_chunk(b"PLTE", bytes(plte)))
        f.write(make_chunk(b"tRNS", trns))
        f.write(make_chunk(b"IDAT", idat))
        f.write(make_chunk(b"IEND", b""))

def paeth_predictor(a, b, c):
    p = a + b - c
    pa = abs(p - a)
    pb = abs(p - b)
    pc = abs(p - c)
    if pa <= pb and pa <= pc:
        return a
    elif pb <= pc:
        return b
    return c

def read_indexed_png(path):
    """
    Reads an indexed-color PNG (bit_depth 1, 2, 4, or 8; color_type=3) and returns:
      (width, height, pixels_2d, palette_rgb888_16)
    """
    with open(path, "rb") as f:
        data = f.read()
    if data[:8] != PNG_SIG:
        raise ValueError(f"{path}: Not a valid PNG file")

    pos = 8
    width = height = bit_depth = color_type = 0
    plte = []
    idat_chunks = []

    while pos < len(data):
        length = struct.unpack(">I", data[pos:pos+4])[0]
        ctype = data[pos+4:pos+8]
        cdata = data[pos+8:pos+8+length]
        pos += 12 + length

        if ctype == b"IHDR":
            width, height, bit_depth, color_type, comp, filt, interlace = struct.unpack(">IIBBBBB", cdata)
            if color_type != 3:
                raise ValueError(f"{path}: Expected indexed-color PNG (color_type=3), got color_type={color_type}")
            if interlace != 0:
                raise ValueError(f"{path}: Interlaced PNGs are not supported")
        elif ctype == b"PLTE":
            for i in range(0, len(cdata), 3):
                plte.append((cdata[i], cdata[i+1], cdata[i+2]))
        elif ctype == b"IDAT":
            idat_chunks.append(cdata)
        elif ctype == b"IEND":
            break

    while len(plte) < 16:
        plte.append((0, 0, 0))

    raw = zlib.decompress(b"".join(idat_chunks))
    row_bytes = (width * bit_depth + 7) // 8
    stride = 1 + row_bytes

    recon = [[0] * row_bytes for _ in range(height)]
    for y in range(height):
        ftype = raw[y * stride]
        row_in = raw[y * stride + 1 : (y + 1) * stride]
        for i in range(row_bytes):
            x_byte = row_in[i]
            a = recon[y][i - 1] if i > 0 else 0
            b = recon[y - 1][i] if y > 0 else 0
            c = recon[y - 1][i - 1] if (y > 0 and i > 0) else 0
            if ftype == 0:
                val = x_byte
            elif ftype == 1:
                val = (x_byte + a) & 0xFF
            elif ftype == 2:
                val = (x_byte + b) & 0xFF
            elif ftype == 3:
                val = (x_byte + ((a + b) >> 1)) & 0xFF
            elif ftype == 4:
                val = (x_byte + paeth_predictor(a, b, c)) & 0xFF
            else:
                raise ValueError(f"{path}: Unsupported PNG filter {ftype}")
            recon[y][i] = val

    pixels_2d = [[0] * width for _ in range(height)]
    for y in range(height):
        for x in range(width):
            if bit_depth == 8:
                idx = recon[y][x]
            elif bit_depth == 4:
                b_val = recon[y][x // 2]
                idx = (b_val >> 4) if (x % 2 == 0) else (b_val & 0x0F)
            elif bit_depth == 2:
                b_val = recon[y][x // 4]
                shift = 6 - 2 * (x % 4)
                idx = (b_val >> shift) & 0x03
            elif bit_depth == 1:
                b_val = recon[y][x // 8]
                shift = 7 - (x % 8)
                idx = (b_val >> shift) & 0x01
            else:
                raise ValueError(f"{path}: Unsupported bit_depth={bit_depth}")
            pixels_2d[y][x] = idx & 0x0F

    return width, height, pixels_2d, plte[:16]

# -----------------------------------------------------------------------------
# 2. RGB555 <-> RGB888 Conversion Helpers
# -----------------------------------------------------------------------------
def rgb555_word(r5, g5, b5):
    return ((r5 & 0x1F) << 10) | ((g5 & 0x1F) << 5) | (b5 & 0x1F)

def rgb555(r5, g5, b5):
    return struct.pack("<H", rgb555_word(r5, g5, b5))

def rgb5_to_rgb8(r5, g5, b5):
    def exp5(v):
        v &= 0x1F
        return (v << 3) | (v >> 2)
    return (exp5(r5), exp5(g5), exp5(b5))

def rgb8_to_rgb555_word(r8, g8, b8):
    return rgb555_word(r8 >> 3, g8 >> 3, b8 >> 3)

# Default 16-color Palette 2 (Invaders & Invader Explosions) in 5-bit RGB
DEFAULT_P2_RGB5 = [
    (0, 0, 0),       # 0: Transparent
    (31, 31, 31),    # 1: Pure White (Eyes, explosion core)
    (31, 0, 0),      # 2: Arcade Red (Explosion sparks)
    (0, 31, 0),      # 3: Arcade Green (Octopus body)
    (0, 0, 31),      # 4: Arcade Blue
    (31, 31, 0),     # 5: Bright Yellow (Crab body, Octopus eyes)
    (0, 31, 31),     # 6: Cyan (Squid accent)
    (31, 0, 31),     # 7: Magenta/Purple (Squid body)
    (31, 16, 0),     # 8: Bright Orange (Crab claws, explosion embers)
    (15, 23, 31),    # 9: Steel Blue (Octopus tentacles)
    (12, 31, 6),     # 10: Lime Green (Octopus highlights)
    (31, 14, 18),    # 11: Coral/Pink (Squid tentacles)
    (20, 20, 20),    # 12: Mechanical Gray
    (26, 18, 31),    # 13: Lavender (Squid details)
    (31, 24, 0),     # 14: Amber Gold (Explosion flash)
    (31, 31, 31),    # 15: Intense White Highlight
]

# Default 16-color Palette 3 (Tank, UFO, and Missiles) in 5-bit RGB
DEFAULT_P3_RGB5 = [
    (0, 0, 0),       # 0: Transparent
    (31, 31, 31),    # 1: Pure White (Cannon tip, dome reflection, laser core)
    (31, 0, 0),      # 2: Arcade Red (Mystery UFO hull, plunger missile)
    (0, 31, 0),      # 3: Arcade Green (Player Tank hull)
    (0, 0, 31),      # 4: Arcade Blue (Missile trail)
    (31, 31, 0),     # 5: Bright Yellow (UFO portholes, rolling missile)
    (0, 31, 31),     # 6: Cyan (Tank cannon shaft, UFO portholes, laser glow)
    (31, 0, 31),     # 7: Magenta/Purple (UFO cockpit dome)
    (31, 16, 0),     # 8: Bright Orange (UFO rim lights & thrusters)
    (15, 23, 31),    # 9: Steel Blue (Tank treads)
    (12, 31, 6),     # 10: Lime Green (Tank cupola highlights)
    (31, 14, 18),    # 11: Coral/Pink
    (20, 20, 20),    # 12: Mechanical Gray
    (26, 18, 31),    # 13: Lavender
    (31, 24, 0),     # 14: Amber Gold
    (31, 31, 31),    # 15: Intense White Highlight
]

# Default Invader & Explosion 12x8 frames (9 frames total = 12x72 sheet)
DEFAULT_INVADER_FRAMES = [
    # 0: Squid Frame 0
    [
        [0,0,0,0,7,7,7,7,0,0,0,0],
        [0,0,0,7,7,7,7,7,7,0,0,0],
        [0,0,7,7,7,7,7,7,7,7,0,0],
        [0,0,7,7,1,7,7,1,7,7,0,0],
        [0,0,7,7,7,7,7,7,7,7,0,0],
        [0,0,0,0,11,0,0,11,0,0,0,0],
        [0,0,0,11,0,11,11,0,11,0,0,0],
        [0,0,11,0,11,0,0,11,0,11,0,0],
    ],
    # 1: Squid Frame 1
    [
        [0,0,0,0,7,7,7,7,0,0,0,0],
        [0,0,0,7,7,7,7,7,7,0,0,0],
        [0,0,7,7,7,7,7,7,7,7,0,0],
        [0,0,7,7,1,7,7,1,7,7,0,0],
        [0,0,7,7,7,7,7,7,7,7,0,0],
        [0,0,0,11,11,0,0,11,11,0,0,0],
        [0,0,11,0,0,11,11,0,0,11,0,0],
        [0,0,0,11,0,0,0,0,11,0,0,0],
    ],
    # 2: Crab Frame 0
    [
        [0,0,8,0,0,0,0,8,0,0,0,0],
        [0,0,0,8,0,0,8,0,0,0,0,0],
        [0,0,5,5,5,5,5,5,5,0,0,0],
        [0,5,5,1,5,5,5,1,5,5,0,0],
        [0,5,5,5,5,5,5,5,5,5,0,0],
        [8,0,5,5,5,5,5,5,0,8,0,0],
        [8,0,8,0,0,0,0,8,0,8,0,0],
        [0,0,0,8,8,0,8,8,0,0,0,0],
    ],
    # 3: Crab Frame 1
    [
        [0,0,8,0,0,0,0,8,0,0,0,0],
        [8,0,0,8,0,0,8,0,0,8,0,0],
        [8,0,5,5,5,5,5,5,0,8,0,0],
        [5,5,5,1,5,5,5,1,5,5,5,0],
        [5,5,5,5,5,5,5,5,5,5,5,0],
        [0,0,5,5,5,5,5,5,5,0,0,0],
        [0,0,0,8,0,0,8,0,0,0,0,0],
        [0,0,8,0,0,0,0,8,0,0,0,0],
    ],
    # 4: Octopus Frame 0
    [
        [0,0,0,0,3,3,3,3,0,0,0,0],
        [0,0,3,3,3,3,3,3,3,3,0,0],
        [0,3,3,3,3,3,3,3,3,3,3,0],
        [0,3,3,5,5,3,3,5,5,3,3,0],
        [0,3,3,3,3,3,3,3,3,3,3,0],
        [0,0,9,9,0,0,0,0,9,9,0,0],
        [0,9,9,0,9,9,9,9,0,9,9,0],
        [9,0,9,0,0,0,0,0,0,9,0,9],
    ],
    # 5: Octopus Frame 1
    [
        [0,0,0,0,3,3,3,3,0,0,0,0],
        [0,0,3,3,3,3,3,3,3,3,0,0],
        [0,3,3,3,3,3,3,3,3,3,3,0],
        [0,3,3,5,5,3,3,5,5,3,3,0],
        [0,3,3,3,3,3,3,3,3,3,3,0],
        [0,0,0,3,3,3,3,3,3,0,0,0],
        [0,0,9,9,0,0,0,0,9,9,0,0],
        [0,9,9,0,0,0,0,0,0,9,9,0],
    ],
    # 6: Invader Explosion Frame 0 (Inner core flash)
    [
        [0,0,0,0,0,0,0,0,0,0,0,0],
        [0,0,0,5,1,0,0,1,5,0,0,0],
        [0,0,5,1,1,5,5,1,1,5,0,0],
        [0,5,1,1,1,1,1,1,1,1,5,0],
        [0,5,1,1,1,1,1,1,1,1,5,0],
        [0,0,5,1,1,5,5,1,1,5,0,0],
        [0,0,0,5,1,0,0,1,5,0,0,0],
        [0,0,0,0,0,0,0,0,0,0,0,0],
    ],
    # 7: Invader Explosion Frame 1 (Expanding starburst)
    [
        [0,0,2,0,0,0,0,0,0,2,0,0],
        [0,8,0,1,0,0,0,0,1,0,8,0],
        [0,0,8,1,5,0,0,5,1,8,0,0],
        [2,1,5,5,1,1,1,1,5,5,1,2],
        [2,1,5,5,1,1,1,1,5,5,1,2],
        [0,0,8,1,5,0,0,5,1,8,0,0],
        [0,8,0,1,0,0,0,0,1,0,8,0],
        [0,0,2,0,0,0,0,0,0,2,0,0],
    ],
    # 8: Invader Explosion Frame 2 (Dissipating outer embers)
    [
        [2,0,0,8,0,2,2,0,8,0,0,2],
        [0,5,0,0,8,0,0,8,0,0,5,0],
        [8,0,2,0,0,0,0,0,0,2,0,8],
        [0,2,0,0,0,0,0,0,0,0,2,0],
        [0,2,0,0,0,0,0,0,0,0,2,0],
        [8,0,2,0,0,0,0,0,0,2,0,8],
        [0,5,0,0,8,0,0,8,0,0,5,0],
        [2,0,0,8,0,2,2,0,8,0,0,2],
    ],
]

DEFAULT_TANK_16X16 = [
    [0,0,0,0,0,0,0,1, 1,0,0,0,0,0,0,0], # Row 0: Cannon tip (White)
    [0,0,0,0,0,0,0,6, 6,0,0,0,0,0,0,0], # Row 1: Cannon shaft (Cyan)
    [0,0,0,0,0,0,0,6, 6,0,0,0,0,0,0,0], # Row 2: Cannon shaft
    [0,0,0,0,0,0,10,3, 3,10,0,0,0,0,0,0], # Row 3: Cupola (Lime/Green)
    [0,0,0,0,0,10,3,3, 3,3,10,0,0,0,0,0], # Row 4: Cupola base
    [0,0,0,0,3,3,3,3,  3,3,3,3,0,0,0,0], # Row 5: Upper hull
    [0,0,0,3,3,3,3,3,  3,3,3,3,3,0,0,0], # Row 6: Upper hull
    [0,0,3,3,3,3,3,3,  3,3,3,3,3,3,0,0], # Row 7: Upper hull
    [0,3,3,3,3,3,3,3,  3,3,3,3,3,3,3,0], # Row 8: Main chassis
    [3,3,3,3,3,3,3,3,  3,3,3,3,3,3,3,3], # Row 9: Main chassis (16px)
    [3,3,3,3,3,3,3,3,  3,3,3,3,3,3,3,3], # Row 10: Main chassis
    [3,3,3,3,3,3,3,3,  3,3,3,3,3,3,3,3], # Row 11: Main chassis
    [9,9,9,9,9,9,9,9,  9,9,9,9,9,9,9,9], # Row 12: Treads (Steel Blue)
    [9,1,9,9,1,9,9,1,  9,9,1,9,9,1,9,9], # Row 13: Wheels / tread pins
    [9,9,9,9,9,9,9,9,  9,9,9,9,9,9,9,9], # Row 14: Treads bottom
    [0,0,0,0,0,0,0,0,  0,0,0,0,0,0,0,0], # Row 15: Ground clearance
]

DEFAULT_UFO_16X16 = [
    [0,0,0,0,0,0,0,0,  0,0,0,0,0,0,0,0], # Row 0
    [0,0,0,0,0,0,0,0,  0,0,0,0,0,0,0,0], # Row 1
    [0,0,0,0,0,1,1,1,  1,1,1,0,0,0,0,0], # Row 2: Dome reflection
    [0,0,0,0,7,7,7,7,  7,7,7,7,0,0,0,0], # Row 3: Cockpit dome (Magenta)
    [0,0,0,2,2,2,2,2,  2,2,2,2,2,0,0,0], # Row 4: Saucer slope
    [0,0,2,2,2,2,2,2,  2,2,2,2,2,2,0,0], # Row 5: Saucer slope
    [0,2,2,2,2,2,2,2,  2,2,2,2,2,2,2,0], # Row 6: Saucer rim
    [2,2,8,2,2,8,2,2,  2,2,8,2,2,8,2,2], # Row 7: Upper rim lights
    [2,5,2,6,2,5,2,6,  2,5,2,6,2,5,2,2], # Row 8: Porthole lights (Yellow/Cyan)
    [2,2,2,2,2,2,2,2,  2,2,2,2,2,2,2,2], # Row 9: Lower rim
    [0,2,2,2,2,2,2,2,  2,2,2,2,2,2,2,0], # Row 10: Inward slope
    [0,0,2,2,2,2,2,2,  2,2,2,2,2,2,0,0], # Row 11: Inward slope
    [0,0,0,8,0,0,8,0,  0,8,0,0,8,0,0,0], # Row 12: Thrusters (Orange)
    [0,0,0,0,0,0,0,0,  0,0,0,0,0,0,0,0], # Row 13
    [0,0,0,0,0,0,0,0,  0,0,0,0,0,0,0,0], # Row 14
    [0,0,0,0,0,0,0,0,  0,0,0,0,0,0,0,0], # Row 15
]

def ensure_default_pngs(invaders_png_path, sprites_png_path):
    if not os.path.exists(invaders_png_path):
        inv_pixels = []
        for frame in DEFAULT_INVADER_FRAMES:
            inv_pixels.extend(frame)
        p2_rgb8 = [rgb5_to_rgb8(*c) for c in DEFAULT_P2_RGB5]
        write_indexed_png(invaders_png_path, 12, 72, inv_pixels, p2_rgb8)
        print(f"  [+] Seeded default indexed PNG: {invaders_png_path} (12x72, Palette 2)")

    if not os.path.exists(sprites_png_path):
        spr_pixels = DEFAULT_TANK_16X16 + DEFAULT_UFO_16X16
        p3_rgb8 = [rgb5_to_rgb8(*c) for c in DEFAULT_P3_RGB5]
        write_indexed_png(sprites_png_path, 16, 32, spr_pixels, p3_rgb8)
        print(f"  [+] Seeded default indexed PNG: {sprites_png_path} (16x32, Palette 3)")

# -----------------------------------------------------------------------------
# 3. Palette & Invader Bitmap Generation
# -----------------------------------------------------------------------------
def build_palettes(p2_words, p3_words):
    data = bytearray(2048)

    # --- Palette 0: HUD & Shaded Arcade Font ($D800, offset 0) ---
    p0 = [
        rgb555(0, 0, 0),       # 0: Transparent Black
        rgb555(31, 31, 31),    # 1: Pure White (Primary Font Face)
        rgb555(31, 31, 0),     # 2: Arcade Yellow (Headers, High-Score)
        rgb555(0, 31, 0),      # 3: Arcade Green (Mini-tank lives icon, floor line)
        rgb555(31, 0, 0),      # 4: Arcade Red (UFO icon, warnings)
        rgb555(0, 31, 31),     # 5: Bright Cyan (Wave & credits text)
        rgb555(31, 0, 31),     # 6: Magenta (Accent bevel)
        rgb555(8, 8, 8),       # 7: Dark Gray Drop Shadow (3D font shading)
        rgb555(14, 14, 14),    # 8: Medium Gray Shadow
        rgb555(31, 16, 0),     # 9: Orange
        rgb555(15, 31, 10),    # 10: Lime Highlight
        rgb555(31, 20, 15),    # 11: Peach
        rgb555(18, 18, 28),    # 12: Light Slate
        rgb555(24, 16, 31),    # 13: Lavender
        rgb555(31, 26, 8),     # 14: Warm Gold
        rgb555(31, 31, 31),    # 15: Bright White Highlight
    ]
    for i, c in enumerate(p0):
        data[i * 2 : i * 2 + 2] = c

    # --- Palette 1: Layer 1 Shields (0..3) & Layer 3 Starfield (16..31) ($DA00, offset 512) ---
    p1_shields = [
        rgb555(0, 0, 0),       # 0: Transparent (Eroded crater background)
        rgb555(0, 14, 0),      # 1: Dark Green Shadow
        rgb555(0, 31, 0),      # 2: Classic Arcade Green
        rgb555(16, 31, 0),     # 3: Highlight Lime Green
    ]
    for i, c in enumerate(p1_shields):
        data[512 + i * 2 : 512 + i * 2 + 2] = c

    p1_stars = [
        rgb555(0, 0, 0),       # 16: Deep Space Black
        rgb555(20, 20, 20),    # 17: Dim White Star
        rgb555(26, 26, 26),    # 18: Medium White Star
        rgb555(31, 31, 31),    # 19: Brilliant White Star
        rgb555(10, 16, 28),    # 20: Dim Blue Star
        rgb555(15, 24, 31),    # 21: Bright Cyan Star
        rgb555(18, 14, 31),    # 22: Blue-Violet Star
        rgb555(24, 24, 8),     # 23: Dim Yellow Star
        rgb555(31, 31, 12),    # 24: Golden Star
        rgb555(31, 22, 6),     # 25: Amber Star
        rgb555(24, 8, 8),      # 26: Dim Red Dwarf
        rgb555(31, 12, 10),    # 27: Red Giant
        rgb555(31, 16, 6),     # 28: Orange Star
        rgb555(16, 8, 24),     # 29: Dim Violet Star
        rgb555(26, 12, 31),    # 30: Radiant Magenta Star
        rgb555(31, 31, 28),    # 31: Diamond White Star
    ]
    for i, c in enumerate(p1_stars):
        data[512 + (16 + i) * 2 : 512 + (16 + i) * 2 + 2] = c

    # --- Palette 2: Layer 2 Invaders & Invader Explosions ($DC00, offset 1024) ---
    for i, w in enumerate(p2_words[:16]):
        data[1024 + i * 2 : 1024 + i * 2 + 2] = struct.pack("<H", w)

    # --- Palette 3: Hardware Sprites (Tank, UFO, Missiles) ($DE00, offset 1536) ---
    for i, w in enumerate(p3_words[:16]):
        data[1536 + i * 2 : 1536 + i * 2 + 2] = struct.pack("<H", w)

    return data

def write_invaders_inc(inc_path, inv_pixels_2d, p2_words, p3_words):
    """
    Generates build/assets/invaders_bitmaps.inc containing palette_2_data,
    palette_3_data, and the 9 12x8 4bpp invader & explosion frames.
    """
    frame_labels = [
        "invader_squid_f0",
        "invader_squid_f1",
        "invader_crab_f0",
        "invader_crab_f1",
        "invader_octo_f0",
        "invader_octo_f1",
        "invader_explosion_f0",
        "invader_explosion_f1",
        "invader_explosion_f2",
    ]
    lines = [
        "; Auto-generated by tools/generate_assets.py from assets/invaders.png & assets/sprites.png",
        "",
        "palette_2_data:",
    ]
    for i, w in enumerate(p2_words[:16]):
        lines.append(f"        .word   ${w:04X}               ; Palette 2 Color {i}")
    lines.append("        .res    (256 - 16) * 2, 0")
    lines.append("")
    lines.append("palette_3_data:")
    for i, w in enumerate(p3_words[:16]):
        lines.append(f"        .word   ${w:04X}               ; Palette 3 Color {i}")
    lines.append("        .res    (256 - 16) * 2, 0")
    lines.append("")

    for f_idx, label in enumerate(frame_labels):
        if label == "invader_explosion_f1":
            lines.append("invader_explosion:")
        lines.append(f"{label}:")
        y_base = f_idx * 8
        for row in range(8):
            row_pixels = inv_pixels_2d[y_base + row]
            packed = []
            for b in range(6):
                hi = row_pixels[b * 2] & 0x0F
                lo = row_pixels[b * 2 + 1] & 0x0F
                packed.append(f"${(hi << 4) | lo:02X}")
            lines.append(f"        .byte   {', '.join(packed)}")
        lines.append("")

    with open(inc_path, "w") as f:
        f.write("\n".join(lines))

# -----------------------------------------------------------------------------
# 4. 8x8 Tile Bitmap Generation (256 Tiles x 8 Rows x 8 Pixels)
# -----------------------------------------------------------------------------
tiles_pixels = [[0] * 64 for _ in range(256)]

def set_pixel(tile_idx, x, y, color):
    if 0 <= x < 8 and 0 <= y < 8:
        tiles_pixels[tile_idx][y * 8 + x] = color

FONT_GLYPHS = {
    0x20: [0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00],
    0x21: [0x18, 0x18, 0x18, 0x18, 0x18, 0x00, 0x18, 0x00],
    0x22: [0x66, 0x66, 0x66, 0x00, 0x00, 0x00, 0x00, 0x00],
    0x23: [0x36, 0x36, 0x7F, 0x36, 0x7F, 0x36, 0x36, 0x00],
    0x24: [0x18, 0x3E, 0x60, 0x3C, 0x06, 0x7C, 0x18, 0x00],
    0x25: [0x00, 0x63, 0x66, 0x0C, 0x18, 0x33, 0x63, 0x00],
    0x26: [0x1C, 0x36, 0x1C, 0x38, 0x6B, 0x66, 0x3B, 0x00],
    0x27: [0x18, 0x18, 0x10, 0x00, 0x00, 0x00, 0x00, 0x00],
    0x28: [0x0C, 0x18, 0x30, 0x30, 0x30, 0x18, 0x0C, 0x00],
    0x29: [0x30, 0x18, 0x0C, 0x0C, 0x0C, 0x18, 0x30, 0x00],
    0x2A: [0x00, 0x66, 0x3C, 0xFF, 0x3C, 0x66, 0x00, 0x00],
    0x2B: [0x00, 0x18, 0x18, 0x7E, 0x18, 0x18, 0x00, 0x00],
    0x2C: [0x00, 0x00, 0x00, 0x00, 0x00, 0x18, 0x18, 0x10],
    0x2D: [0x00, 0x00, 0x00, 0x7E, 0x00, 0x00, 0x00, 0x00],
    0x2E: [0x00, 0x00, 0x00, 0x00, 0x00, 0x18, 0x18, 0x00],
    0x2F: [0x03, 0x06, 0x0C, 0x18, 0x30, 0x60, 0xC0, 0x00],
    0x30: [0x3C, 0x66, 0x6E, 0x76, 0x66, 0x66, 0x3C, 0x00],
    0x31: [0x18, 0x38, 0x18, 0x18, 0x18, 0x18, 0x7E, 0x00],
    0x32: [0x3C, 0x66, 0x06, 0x0C, 0x18, 0x30, 0x7E, 0x00],
    0x33: [0x3C, 0x66, 0x06, 0x1C, 0x06, 0x66, 0x3C, 0x00],
    0x34: [0x0C, 0x1C, 0x2C, 0x4C, 0x7E, 0x0C, 0x0C, 0x00],
    0x35: [0x7E, 0x60, 0x7C, 0x06, 0x06, 0x66, 0x3C, 0x00],
    0x36: [0x1C, 0x30, 0x60, 0x7C, 0x66, 0x66, 0x3C, 0x00],
    0x37: [0x7E, 0x06, 0x0C, 0x18, 0x18, 0x18, 0x18, 0x00],
    0x38: [0x3C, 0x66, 0x66, 0x3C, 0x66, 0x66, 0x3C, 0x00],
    0x39: [0x3C, 0x66, 0x66, 0x3E, 0x06, 0x0C, 0x38, 0x00],
    0x3A: [0x00, 0x18, 0x18, 0x00, 0x18, 0x18, 0x00, 0x00],
    0x3B: [0x00, 0x18, 0x18, 0x00, 0x18, 0x18, 0x10, 0x00],
    0x3C: [0x06, 0x0C, 0x18, 0x30, 0x18, 0x0C, 0x06, 0x00],
    0x3D: [0x00, 0x7E, 0x00, 0x00, 0x7E, 0x00, 0x00, 0x00],
    0x3E: [0x30, 0x18, 0x0C, 0x06, 0x0C, 0x18, 0x30, 0x00],
    0x3F: [0x3C, 0x66, 0x0C, 0x18, 0x18, 0x00, 0x18, 0x00],
    0x40: [0x3C, 0x42, 0x99, 0xA5, 0x99, 0x42, 0x3C, 0x00],
    0x41: [0x18, 0x3C, 0x66, 0x66, 0x7E, 0x66, 0x66, 0x00],
    0x42: [0x7C, 0x66, 0x66, 0x7C, 0x66, 0x66, 0x7C, 0x00],
    0x43: [0x3C, 0x66, 0x60, 0x60, 0x60, 0x66, 0x3C, 0x00],
    0x44: [0x78, 0x6C, 0x66, 0x66, 0x66, 0x6C, 0x78, 0x00],
    0x45: [0x7E, 0x60, 0x60, 0x7C, 0x60, 0x60, 0x7E, 0x00],
    0x46: [0x7E, 0x60, 0x60, 0x7C, 0x60, 0x60, 0x60, 0x00],
    0x47: [0x3C, 0x66, 0x60, 0x6E, 0x66, 0x66, 0x3A, 0x00],
    0x48: [0x66, 0x66, 0x66, 0x7E, 0x66, 0x66, 0x66, 0x00],
    0x49: [0x3C, 0x18, 0x18, 0x18, 0x18, 0x18, 0x3C, 0x00],
    0x4A: [0x1E, 0x0C, 0x0C, 0x0C, 0x0C, 0x6C, 0x38, 0x00],
    0x4B: [0x66, 0x6C, 0x78, 0x70, 0x78, 0x6C, 0x66, 0x00],
    0x4C: [0x60, 0x60, 0x60, 0x60, 0x60, 0x60, 0x7E, 0x00],
    0x4D: [0x63, 0x77, 0x7F, 0x6B, 0x63, 0x63, 0x63, 0x00],
    0x4E: [0x66, 0x76, 0x7E, 0x7E, 0x6E, 0x66, 0x66, 0x00],
    0x4F: [0x3C, 0x66, 0x66, 0x66, 0x66, 0x66, 0x3C, 0x00],
    0x50: [0x7C, 0x66, 0x66, 0x7C, 0x60, 0x60, 0x60, 0x00],
    0x51: [0x3C, 0x66, 0x66, 0x66, 0x66, 0x3C, 0x0E, 0x00],
    0x52: [0x7C, 0x66, 0x66, 0x7C, 0x78, 0x6C, 0x66, 0x00],
    0x53: [0x3C, 0x66, 0x60, 0x3C, 0x06, 0x66, 0x3C, 0x00],
    0x54: [0x7E, 0x18, 0x18, 0x18, 0x18, 0x18, 0x18, 0x00],
    0x55: [0x66, 0x66, 0x66, 0x66, 0x66, 0x66, 0x3C, 0x00],
    0x56: [0x66, 0x66, 0x66, 0x66, 0x66, 0x3C, 0x18, 0x00],
    0x57: [0x63, 0x63, 0x63, 0x6B, 0x7F, 0x77, 0x63, 0x00],
    0x58: [0x66, 0x66, 0x3C, 0x18, 0x3C, 0x66, 0x66, 0x00],
    0x59: [0x66, 0x66, 0x66, 0x3C, 0x18, 0x18, 0x18, 0x00],
    0x5A: [0x7E, 0x06, 0x0C, 0x18, 0x30, 0x60, 0x7E, 0x00],
    0x5B: [0x3C, 0x30, 0x30, 0x30, 0x30, 0x30, 0x3C, 0x00],
    0x5C: [0xC0, 0x60, 0x30, 0x18, 0x0C, 0x06, 0x03, 0x00],
    0x5D: [0x3C, 0x0C, 0x0C, 0x0C, 0x0C, 0x0C, 0x3C, 0x00],
    0x5E: [0x18, 0x3C, 0x66, 0x00, 0x00, 0x00, 0x00, 0x00],
    0x5F: [0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xFF, 0x00],
}

def render_shaded_font():
    for ch, rows in FONT_GLYPHS.items():
        if ch == 0x20:
            continue
        for y, row_bits in enumerate(rows):
            for x in range(8):
                if (row_bits >> (7 - x)) & 1:
                    set_pixel(ch, x + 1, y + 1, 7)
        for y, row_bits in enumerate(rows):
            for x in range(8):
                if (row_bits >> (7 - x)) & 1:
                    set_pixel(ch, x, y, 1)

def render_game_icons():
    mini_tank = [
        [0,0,0,1,0,0,0,0],
        [0,0,3,3,3,0,0,0],
        [0,3,3,3,3,3,0,0],
        [3,3,3,3,3,3,3,0],
        [3,3,3,3,3,3,3,0],
        [7,7,7,7,7,7,7,0],
        [0,0,0,0,0,0,0,0],
        [0,0,0,0,0,0,0,0],
    ]
    for y in range(8):
        for x in range(8):
            if mini_tank[y][x]:
                set_pixel(0x10, x, y, mini_tank[y][x])
                set_pixel(0x7E, x, y, mini_tank[y][x])

    squid_icon = [
        [0,0,0,6,6,0,0,0],
        [0,0,6,6,6,6,0,0],
        [0,6,6,6,6,6,6,0],
        [0,6,1,6,6,1,6,0],
        [0,6,6,6,6,6,6,0],
        [0,0,6,0,0,6,0,0],
        [0,6,0,6,6,0,6,0],
        [0,0,0,0,0,0,0,0],
    ]
    for y in range(8):
        for x in range(8):
            if squid_icon[y][x]:
                set_pixel(0x11, x, y, squid_icon[y][x])

    crab_icon = [
        [0,2,0,0,0,0,2,0],
        [0,0,2,0,0,2,0,0],
        [0,2,2,2,2,2,2,0],
        [2,2,1,2,2,1,2,2],
        [2,2,2,2,2,2,2,2],
        [0,2,2,2,2,2,2,0],
        [0,2,0,0,0,0,2,0],
        [0,0,0,0,0,0,0,0],
    ]
    for y in range(8):
        for x in range(8):
            if crab_icon[y][x]:
                set_pixel(0x12, x, y, crab_icon[y][x])

    octo_icon = [
        [0,0,3,3,3,3,0,0],
        [0,3,3,3,3,3,3,0],
        [3,3,3,3,3,3,3,3],
        [3,3,1,3,3,1,3,3],
        [3,3,3,3,3,3,3,3],
        [0,3,0,3,3,0,3,0],
        [3,0,0,0,0,0,0,3],
        [0,0,0,0,0,0,0,0],
    ]
    for y in range(8):
        for x in range(8):
            if octo_icon[y][x]:
                set_pixel(0x13, x, y, octo_icon[y][x])

    ufo_icon = [
        [0,0,0,4,4,0,0,0],
        [0,0,4,4,4,4,0,0],
        [0,4,4,4,4,4,4,0],
        [4,4,2,4,4,2,4,4],
        [4,4,4,4,4,4,4,4],
        [0,0,4,0,0,4,0,0],
        [0,0,0,0,0,0,0,0],
        [0,0,0,0,0,0,0,0],
    ]
    for y in range(8):
        for x in range(8):
            if ufo_icon[y][x]:
                set_pixel(0x14, x, y, ufo_icon[y][x])

    for x in range(8):
        set_pixel(0x15, x, 6, 3)
        set_pixel(0x15, x, 7, 7)

def render_hardware_sprites(sprites_pixels_2d):
    """
    Renders 4bpp hardware sprite tiles (using Palette 3):
    Tiles 128..131: 16x16 Melded Player Tank (from rows 0..15 of assets/sprites.png)
    Tiles 132..135: 16x16 Melded Mystery UFO (from rows 16..31 of assets/sprites.png)
    Tile 136: Player Missile
    Tiles 137..139: Invader Missile Rolling (3 frames)
    Tiles 140..142: Invader Missile Plunger (3 frames)
    Tiles 143..145: Invader Missile Squiggly (3 frames)
    """
    # 1. 16x16 Melded Player Tank (rows 0..15)
    for y in range(16):
        for x in range(16):
            c = sprites_pixels_2d[y][x]
            if c:
                if y < 8 and x < 8:
                    set_pixel(128, x, y, c)
                elif y < 8 and x >= 8:
                    set_pixel(129, x - 8, y, c)
                elif y >= 8 and x < 8:
                    set_pixel(130, x, y - 8, c)
                else:
                    set_pixel(131, x - 8, y - 8, c)

    # 2. 16x16 Melded Mystery UFO (rows 16..31)
    for y in range(16):
        for x in range(16):
            c = sprites_pixels_2d[16 + y][x]
            if c:
                if y < 8 and x < 8:
                    set_pixel(132, x, y, c)
                elif y < 8 and x >= 8:
                    set_pixel(133, x - 8, y, c)
                elif y >= 8 and x < 8:
                    set_pixel(134, x, y - 8, c)
                else:
                    set_pixel(135, x - 8, y - 8, c)

    # 3. Player Missile (Tile 136: 8x8 Laser beam)
    for y in range(8):
        set_pixel(136, 3, y, 6)
        set_pixel(136, 4, y, 1)

    # 4. Invader Missile Type 0: Rolling (Tiles 137..139)
    rolling_f0 = [
        [0,0,0,1,0,0,0,0],
        [0,0,5,1,5,0,0,0],
        [0,0,0,1,0,0,0,0],
        [0,0,0,1,0,0,0,0],
        [0,0,5,1,5,0,0,0],
        [0,0,0,1,0,0,0,0],
        [0,0,0,1,0,0,0,0],
        [0,0,0,0,0,0,0,0],
    ]
    rolling_f1 = [
        [0,0,0,0,0,0,0,0],
        [0,0,0,1,0,0,0,0],
        [0,5,0,1,0,5,0,0],
        [0,0,0,1,0,0,0,0],
        [0,0,0,1,0,0,0,0],
        [0,5,0,1,0,5,0,0],
        [0,0,0,1,0,0,0,0],
        [0,0,0,0,0,0,0,0],
    ]
    rolling_f2 = [
        [0,0,5,1,5,0,0,0],
        [0,0,0,1,0,0,0,0],
        [0,0,0,1,0,0,0,0],
        [0,0,5,1,5,0,0,0],
        [0,0,0,1,0,0,0,0],
        [0,0,0,1,0,0,0,0],
        [0,0,5,1,5,0,0,0],
        [0,0,0,0,0,0,0,0],
    ]
    for frame_idx, rf in enumerate([rolling_f0, rolling_f1, rolling_f2]):
        for y in range(8):
            for x in range(8):
                if rf[y][x]:
                    set_pixel(137 + frame_idx, x, y, rf[y][x])

    # 5. Invader Missile Type 1: Plunger (Tiles 140..142)
    for frame_idx in range(3):
        t_idx = 140 + frame_idx
        for y in range(8):
            set_pixel(t_idx, 3, y, 1)
        head_y = (frame_idx * 2 + 1) % 7
        set_pixel(t_idx, 2, head_y, 2)
        set_pixel(t_idx, 3, head_y, 1)
        set_pixel(t_idx, 4, head_y, 2)

    # 6. Invader Missile Type 2: Squiggly (Tiles 143..145)
    for frame_idx in range(3):
        t_idx = 143 + frame_idx
        for y in range(8):
            phase = (y + frame_idx) % 4
            x = 3 if phase in (0, 1) else 4
            set_pixel(t_idx, x, y, 6)
            set_pixel(t_idx, x - 1 if x == 4 else x + 1, y, 1)

def pack_planar_tiles():
    bank4 = bytearray(2048)
    bank5 = bytearray(2048)
    bank6 = bytearray(2048)
    bank7 = bytearray(2048)

    for t in range(256):
        for y in range(8):
            byte_idx = t * 8 + y
            b0 = b1 = b2 = b3 = 0
            for x in range(8):
                color = tiles_pixels[t][y * 8 + x] & 0x0F
                bit_pos = 7 - x
                if color & 1: b0 |= (1 << bit_pos)
                if color & 2: b1 |= (1 << bit_pos)
                if color & 4: b2 |= (1 << bit_pos)
                if color & 8: b3 |= (1 << bit_pos)
            bank4[byte_idx] = b0
            bank5[byte_idx] = b1
            bank6[byte_idx] = b2
            bank7[byte_idx] = b3

    return bank4 + bank5, bank6 + bank7

def rgb555_to_pico_bytes(w):
    r4 = (w >> 11) & 0x0F
    g4 = (w >> 6) & 0x0F
    b4 = (w >> 1) & 0x0F
    return (r4, (g4 << 4) | b4)

def pack_linear_4bpp_tile(tile_64):
    out = []
    for y in range(8):
        for b in range(4):
            hi = tile_64[y * 8 + b * 2] & 0x0F
            lo = tile_64[y * 8 + b * 2 + 1] & 0x0F
            out.append((hi << 4) | lo)
    return out

def format_byte_rows(byte_list, per_line=16):
    lines = []
    for i in range(0, len(byte_list), per_line):
        chunk = byte_list[i:i + per_line]
        lines.append("        .byte   " + ", ".join(f"${b:02X}" for b in chunk))
    return lines

def write_ac6502_assets_inc(ac_inc_path, inv_pixels_2d, spr_pixels_2d, p2_words, p3_words):
    """
    Generates build/assets/ac6502_assets.inc containing PICOVDP 12-bit palettes,
    starfield twinkle tables, linear 4bpp font/HUD tiles (16..95), and TMS9918
    16x16 4bpp sprite patterns for Invaders, Tank, UFO, and Missiles.
    """
    p0_words = [
        rgb555_word(0, 0, 0),       # 0: Transparent Black
        rgb555_word(31, 31, 31),    # 1: Pure White
        rgb555_word(31, 31, 0),     # 2: Arcade Yellow
        rgb555_word(0, 31, 0),      # 3: Arcade Green
        rgb555_word(31, 0, 0),      # 4: Arcade Red
        rgb555_word(0, 31, 31),     # 5: Bright Cyan
        rgb555_word(31, 0, 31),     # 6: Magenta
        rgb555_word(8, 8, 8),       # 7: Dark Gray Drop Shadow
        rgb555_word(14, 14, 14),    # 8: Medium Gray Shadow
        rgb555_word(31, 16, 0),     # 9: Orange
        rgb555_word(15, 31, 10),    # 10: Lime Highlight
        rgb555_word(31, 20, 15),    # 11: Peach
        rgb555_word(18, 18, 28),    # 12: Light Slate
        rgb555_word(24, 16, 31),    # 13: Lavender
        rgb555_word(31, 26, 8),     # 14: Warm Gold
        rgb555_word(31, 31, 31),    # 15: Bright White Highlight
    ]
    p1_stars_words = [
        rgb555_word(0, 0, 0),       # 0: Deep Space Black
        rgb555_word(20, 20, 20),    # 1: Dim White Star
        rgb555_word(26, 26, 26),    # 2: Medium White Star
        rgb555_word(31, 31, 31),    # 3: Brilliant White Star
        rgb555_word(10, 16, 28),    # 4: Dim Blue Star
        rgb555_word(15, 24, 31),    # 5: Bright Cyan Star
        rgb555_word(18, 14, 31),    # 6: Blue-Violet Star
        rgb555_word(24, 24, 8),     # 7: Dim Yellow Star
        rgb555_word(31, 31, 12),    # 8: Golden Star
        rgb555_word(31, 22, 6),     # 9: Amber Star
        rgb555_word(24, 8, 8),      # 10: Dim Red Dwarf
        rgb555_word(31, 12, 10),    # 11: Red Giant
        rgb555_word(31, 16, 6),     # 12: Orange Star
        rgb555_word(16, 8, 24),     # 13: Dim Violet Star
        rgb555_word(26, 12, 31),    # 14: Radiant Magenta Star
        rgb555_word(31, 31, 28),    # 15: Diamond White Star
    ]
    p4_shields_words = [
        rgb555_word(0, 0, 0),       # 0: Transparent
        rgb555_word(0, 14, 0),      # 1: Dark Green Shadow
        rgb555_word(0, 31, 0),      # 2: Classic Arcade Green
        rgb555_word(16, 31, 0),     # 3: Highlight Lime Green
    ] + [0] * 12

    pal_bytes = []
    for subpal in [p0_words, p1_stars_words, p2_words[:16], p3_words[:16], p4_shields_words]:
        for w in subpal:
            b0, b1 = rgb555_to_pico_bytes(w)
            pal_bytes.extend([b0, b1])

    twinkle_tables = [
        ("star_twinkle_white_pico", [
            0x1082, 0x2104, 0x3186, 0x4208, 0x528A, 0x630C, 0x738E, 0x7FFF,
            0x738E, 0x630C, 0x528A, 0x4208, 0x3186, 0x2104, 0x1082, 0x0841
        ]),
        ("star_twinkle_cyan_pico", [
            0x0088, 0x0110, 0x0198, 0x0220, 0x02A8, 0x0330, 0x03B8, 0x03FF,
            0x03B8, 0x0330, 0x02A8, 0x0220, 0x0198, 0x0110, 0x0088, 0x0044
        ]),
        ("star_twinkle_yellow_pico", [
            0x1080, 0x2100, 0x3180, 0x4200, 0x5280, 0x6300, 0x7380, 0x7FE0,
            0x7380, 0x6300, 0x5280, 0x4200, 0x3180, 0x2100, 0x1080, 0x0840
        ]),
        ("star_twinkle_red_pico", [
            0x1000, 0x2000, 0x3000, 0x4000, 0x5000, 0x6000, 0x7000, 0x7C00,
            0x7000, 0x6000, 0x5000, 0x4000, 0x3000, 0x2000, 0x1000, 0x0800
        ]),
    ]

    # Font & HUD tiles 16..95 (80 tiles * 32 bytes = 2560 bytes)
    font_bytes = []
    for t in range(16, 96):
        font_bytes.extend(pack_linear_4bpp_tile(tiles_pixels[t]))

    # Invader & Explosion 16x16 top-half sprites (9 frames * 64 bytes: TL 32B + TR 32B)
    inv_spr_bytes = []
    for f_idx in range(9):
        y_base = f_idx * 8
        tl = [0] * 64
        tr = [0] * 64
        for y in range(8):
            row = inv_pixels_2d[y_base + y]
            for x in range(8):
                tl[y * 8 + x] = row[x] & 0x0F
            for x in range(4):
                tr[y * 8 + x] = row[8 + x] & 0x0F
        inv_spr_bytes.extend(pack_linear_4bpp_tile(tl))
        inv_spr_bytes.extend(pack_linear_4bpp_tile(tr))

    # Tank & UFO 16x16 sprites in TMS9918 order: TL (128/132), BL (130/134), TR (129/133), BR (131/135)
    tank_ufo_bytes = []
    for base_t in (128, 132):
        for q_t in (base_t + 0, base_t + 2, base_t + 1, base_t + 3):
            tank_ufo_bytes.extend(pack_linear_4bpp_tile(tiles_pixels[q_t]))

    # Missile 8x8 TL tiles (tiles 136..145 = 10 tiles * 32 bytes = 320 bytes)
    missile_bytes = []
    for t in range(136, 146):
        missile_bytes.extend(pack_linear_4bpp_tile(tiles_pixels[t]))

    lines = [
        "; Auto-generated by tools/generate_assets.py for AC6502 PICOVDP",
        "",
        "ac6502_palettes_data:",
    ]
    lines.extend(format_byte_rows(pal_bytes, 16))
    lines.append("")

    for label, words in twinkle_tables:
        lines.append(f"{label}:")
        t_bytes = []
        for w in words:
            b0, b1 = rgb555_to_pico_bytes(w)
            t_bytes.extend([b0, b1])
        lines.extend(format_byte_rows(t_bytes, 16))
        lines.append("")

    lines.append("ac6502_font_tiles:")
    lines.extend(format_byte_rows(font_bytes, 16))
    lines.append("")

    lines.append("ac6502_invader_sprites:")
    lines.extend(format_byte_rows(inv_spr_bytes, 16))
    lines.append("")

    lines.append("ac6502_tank_ufo_sprites:")
    lines.extend(format_byte_rows(tank_ufo_bytes, 16))
    lines.append("")

    lines.append("ac6502_missile_sprites:")
    lines.extend(format_byte_rows(missile_bytes, 16))
    lines.append("")

    with open(ac_inc_path, "w") as f:
        f.write("\n".join(lines))

def main():
    parser = argparse.ArgumentParser(description="Generate VC83 Invaders assets from indexed PNGs")
    parser.add_argument("--outdir", required=True, help="Directory to save generated asset binaries")
    parser.add_argument("--assets-dir", default="assets", help="Directory containing editable indexed PNGs")
    args = parser.parse_args()

    os.makedirs(args.outdir, exist_ok=True)
    os.makedirs(args.assets_dir, exist_ok=True)

    invaders_png = os.path.join(args.assets_dir, "invaders.png")
    sprites_png = os.path.join(args.assets_dir, "sprites.png")

    ensure_default_pngs(invaders_png, sprites_png)

    w_inv, h_inv, inv_pixels, p2_rgb8 = read_indexed_png(invaders_png)
    if (w_inv, h_inv) != (12, 72):
        raise ValueError(f"{invaders_png}: Expected 12x72 dimensions, got {w_inv}x{h_inv}")

    w_spr, h_spr, spr_pixels, p3_rgb8 = read_indexed_png(sprites_png)
    if (w_spr, h_spr) != (16, 32):
        raise ValueError(f"{sprites_png}: Expected 16x32 dimensions, got {w_spr}x{h_spr}")

    p2_words = [0] + [rgb8_to_rgb555_word(*c) for c in p2_rgb8[1:16]]
    p3_words = [0] + [rgb8_to_rgb555_word(*c) for c in p3_rgb8[1:16]]

    # 1. Write invaders_bitmaps.inc for ca65 inclusion in src/artwork.s
    inc_path = os.path.join(args.outdir, "invaders_bitmaps.inc")
    write_invaders_inc(inc_path, inv_pixels, p2_words, p3_words)
    print(f"  [+] Invader Bitmaps & Palettes 2/3 ASM: {inc_path}")

    # 2. Palettes binary
    palettes_bin = build_palettes(p2_words, p3_words)
    palettes_path = os.path.join(args.outdir, "palettes.bin")
    with open(palettes_path, "wb") as f:
        f.write(palettes_bin)
    print(f"  [+] Palettes: {palettes_path} ({len(palettes_bin)} bytes)")

    # 3. Font, Icons & Sprites
    render_shaded_font()
    render_game_icons()
    render_hardware_sprites(spr_pixels)
    font_bin, tiles_bin = pack_planar_tiles()

    font_path = os.path.join(args.outdir, "font.bin")
    with open(font_path, "wb") as f:
        f.write(font_bin)
    print(f"  [+] Font & HUD: {font_path} ({len(font_bin)} bytes)")

    tiles_path = os.path.join(args.outdir, "tiles.bin")
    with open(tiles_path, "wb") as f:
        f.write(tiles_bin)
    print(f"  [+] Sprites: {tiles_path} ({len(tiles_bin)} bytes)")

    ac_inc_path = os.path.join(args.outdir, "ac6502_assets.inc")
    write_ac6502_assets_inc(ac_inc_path, inv_pixels, spr_pixels, p2_words, p3_words)
    print(f"  [+] AC6502 PICOVDP Assets ASM: {ac_inc_path}")

if __name__ == "__main__":
    main()
