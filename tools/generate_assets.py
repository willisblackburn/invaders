#!/usr/bin/env python3
"""
tools/generate_assets.py - VC83 Space Invaders Custom Artwork & Asset Generator

Generates genuine, authentic arcade assets for VC83 Space Invaders:
1. build/assets/font.bin (4,096 bytes):
   - Bank 4 (2,048 bytes): Bitplane 0 for all 256 tiles
   - Bank 5 (2,048 bytes): Bitplane 1 for all 256 tiles
   Mapped to Tile RAM Bank 4 ($A2:0x0000).
   Contains custom 4bpp 1970s arcade font with 3D drop-shadows, punctuation,
   and game icons (mini-tank lives icon, invader icons, UFO icon, floor line).

2. build/assets/tiles.bin (4,096 bytes):
   - Bank 6 (2,048 bytes): Bitplane 2 for all 256 tiles
   - Bank 7 (2,048 bytes): Bitplane 3 for all 256 tiles
   Mapped to Tile RAM Bank 6 ($A3:0x0000).
   Contains bitplanes 2 and 3 for the 4bpp font, plus hardware sprite patterns
   (16x16 melded Player Tank, 16x16 melded Mystery UFO, Player Missile, and
   animated Invader Missiles).

3. build/assets/palettes.bin (2,048 bytes):
   - Palette 0 (512 bytes): Layer 0 HUD & 4bpp shaded arcade font
   - Palette 1 (512 bytes): Layer 1 Shields (2bpp green shades)
   - Palette 2 (512 bytes): Layer 2 Invaders & Hardware Sprites (15 vibrant arcade colors)
   - Palette 3 (512 bytes): Layer 3 Starfield (15 multi-spectral star colors)
   Mapped to Palette RAM ($B0:0x0800).
"""

import os
import sys
import struct
import argparse

# -----------------------------------------------------------------------------
# 1. 15-Bit RGB555 Helper
# -----------------------------------------------------------------------------
def rgb555(r, g, b):
    """
    Format 15-bit RGB 5/5/5 little-endian word.
    0 rrrrr ggggg bbbbb (r, g, b in 0..31)
    """
    val = ((r & 0x1F) << 10) | ((g & 0x1F) << 5) | (b & 0x1F)
    return struct.pack("<H", val)

# -----------------------------------------------------------------------------
# 2. Palette Definitions
# -----------------------------------------------------------------------------
def build_palettes():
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

    # --- Palette 1: Layer 1 Shields 2bpp ($DA00, offset 512) ---
    p1 = [
        rgb555(0, 0, 0),       # 0: Transparent (Eroded crater background)
        rgb555(0, 14, 0),      # 1: Dark Green Shadow
        rgb555(0, 31, 0),      # 2: Classic Arcade Green
        rgb555(16, 31, 0),     # 3: Highlight Lime Green
    ]
    for i, c in enumerate(p1):
        data[512 + i * 2 : 512 + i * 2 + 2] = c

    # --- Palette 2: Layer 2 Invaders & Hardware Sprites 4bpp ($DC00, offset 1024) ---
    p2 = [
        rgb555(0, 0, 0),       # 0: Transparent
        rgb555(31, 31, 31),    # 1: Pure White (Eyes, player laser, highlights)
        rgb555(31, 0, 0),      # 2: Arcade Red (Mystery UFO body, alien missiles)
        rgb555(0, 31, 0),      # 3: Arcade Green (Player Tank body, Octopus body)
        rgb555(0, 0, 31),      # 4: Arcade Blue (Alien missile trail)
        rgb555(31, 31, 0),     # 5: Bright Yellow (Crab body, explosion sparks)
        rgb555(0, 31, 31),     # 6: Cyan (Player Tank cannon, Squid accent)
        rgb555(31, 0, 31),     # 7: Magenta/Purple (Squid body, UFO trim)
        rgb555(31, 16, 0),     # 8: Bright Orange (Crab accents, UFO lights)
        rgb555(15, 23, 31),    # 9: Steel Blue (Tank treads, Octopus eyes)
        rgb555(12, 31, 6),     # 10: Lime Green (Tank highlights, Octopus highlights)
        rgb555(31, 14, 18),    # 11: Coral/Pink (Squid tentacles, explosion fire)
        rgb555(20, 20, 20),    # 12: Mechanical Gray
        rgb555(26, 18, 31),    # 13: Lavender (Squid details)
        rgb555(31, 24, 0),     # 14: Amber Gold (Explosion flash)
        rgb555(31, 31, 31),    # 15: Intense White Highlight
    ]
    for i, c in enumerate(p2):
        data[1024 + i * 2 : 1024 + i * 2 + 2] = c

    # --- Palette 3: Layer 3 Starfield 4bpp ($DE00, offset 1536) ---
    p3 = [
        rgb555(0, 0, 0),       # 0: Deep Space Black
        rgb555(20, 20, 20),    # 1: Dim White Star
        rgb555(26, 26, 26),    # 2: Medium White Star
        rgb555(31, 31, 31),    # 3: Brilliant White Star
        rgb555(10, 16, 28),    # 4: Dim Blue Star
        rgb555(15, 24, 31),    # 5: Bright Cyan Star
        rgb555(18, 14, 31),    # 6: Blue-Violet Star
        rgb555(24, 24, 8),     # 7: Dim Yellow Star
        rgb555(31, 31, 12),    # 8: Golden Star
        rgb555(31, 22, 6),     # 9: Amber Star
        rgb555(24, 8, 8),      # 10: Dim Red Dwarf
        rgb555(31, 12, 10),    # 11: Red Giant
        rgb555(31, 16, 6),     # 12: Orange Star
        rgb555(16, 8, 24),     # 13: Dim Violet Star
        rgb555(26, 12, 31),    # 14: Radiant Magenta Star
        rgb555(31, 31, 28),    # 15: Diamond White Star
    ]
    for i, c in enumerate(p3):
        data[1536 + i * 2 : 1536 + i * 2 + 2] = c

    return data

# -----------------------------------------------------------------------------
# 3. 8x8 Tile Bitmap Generation (256 Tiles x 8 Rows x 8 Pixels)
# -----------------------------------------------------------------------------
# Each tile is represented as an 8x8 2D array of 4-bit color indices (0..15).
tiles_pixels = [[0] * 64 for _ in range(256)]

def set_pixel(tile_idx, x, y, color):
    if 0 <= x < 8 and 0 <= y < 8:
        tiles_pixels[tile_idx][y * 8 + x] = color

# Base 1-bit font glyphs for ASCII 32..95 (8 rows of 8 bits)
FONT_GLYPHS = {
    # Space
    0x20: [0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00],
    # !
    0x21: [0x18, 0x18, 0x18, 0x18, 0x18, 0x00, 0x18, 0x00],
    # "
    0x22: [0x66, 0x66, 0x66, 0x00, 0x00, 0x00, 0x00, 0x00],
    # #
    0x23: [0x36, 0x36, 0x7F, 0x36, 0x7F, 0x36, 0x36, 0x00],
    # $
    0x24: [0x18, 0x3E, 0x60, 0x3C, 0x06, 0x7C, 0x18, 0x00],
    # %
    0x25: [0x00, 0x63, 0x66, 0x0C, 0x18, 0x33, 0x63, 0x00],
    # &
    0x26: [0x1C, 0x36, 0x1C, 0x38, 0x6B, 0x66, 0x3B, 0x00],
    # '
    0x27: [0x18, 0x18, 0x10, 0x00, 0x00, 0x00, 0x00, 0x00],
    # (
    0x28: [0x0C, 0x18, 0x30, 0x30, 0x30, 0x18, 0x0C, 0x00],
    # )
    0x29: [0x30, 0x18, 0x0C, 0x0C, 0x0C, 0x18, 0x30, 0x00],
    # *
    0x2A: [0x00, 0x66, 0x3C, 0xFF, 0x3C, 0x66, 0x00, 0x00],
    # +
    0x2B: [0x00, 0x18, 0x18, 0x7E, 0x18, 0x18, 0x00, 0x00],
    # ,
    0x2C: [0x00, 0x00, 0x00, 0x00, 0x00, 0x18, 0x18, 0x10],
    # -
    0x2D: [0x00, 0x00, 0x00, 0x7E, 0x00, 0x00, 0x00, 0x00],
    # .
    0x2E: [0x00, 0x00, 0x00, 0x00, 0x00, 0x18, 0x18, 0x00],
    # /
    0x2F: [0x03, 0x06, 0x0C, 0x18, 0x30, 0x60, 0xC0, 0x00],
    # Digits 0..9 (Classic Arcade 1970s block font)
    0x30: [0x3C, 0x66, 0x6E, 0x76, 0x66, 0x66, 0x3C, 0x00], # 0 (with slash)
    0x31: [0x18, 0x38, 0x18, 0x18, 0x18, 0x18, 0x7E, 0x00], # 1
    0x32: [0x3C, 0x66, 0x06, 0x0C, 0x18, 0x30, 0x7E, 0x00], # 2
    0x33: [0x3C, 0x66, 0x06, 0x1C, 0x06, 0x66, 0x3C, 0x00], # 3
    0x34: [0x0C, 0x1C, 0x2C, 0x4C, 0x7E, 0x0C, 0x0C, 0x00], # 4
    0x35: [0x7E, 0x60, 0x7C, 0x06, 0x06, 0x66, 0x3C, 0x00], # 5
    0x36: [0x1C, 0x30, 0x60, 0x7C, 0x66, 0x66, 0x3C, 0x00], # 6
    0x37: [0x7E, 0x06, 0x0C, 0x18, 0x18, 0x18, 0x18, 0x00], # 7
    0x38: [0x3C, 0x66, 0x66, 0x3C, 0x66, 0x66, 0x3C, 0x00], # 8
    0x39: [0x3C, 0x66, 0x66, 0x3E, 0x06, 0x0C, 0x38, 0x00], # 9
    # :
    0x3A: [0x00, 0x18, 0x18, 0x00, 0x18, 0x18, 0x00, 0x00],
    # ;
    0x3B: [0x00, 0x18, 0x18, 0x00, 0x18, 0x18, 0x10, 0x00],
    # <
    0x3C: [0x06, 0x0C, 0x18, 0x30, 0x18, 0x0C, 0x06, 0x00],
    # =
    0x3D: [0x00, 0x7E, 0x00, 0x00, 0x7E, 0x00, 0x00, 0x00],
    # >
    0x3E: [0x30, 0x18, 0x0C, 0x06, 0x0C, 0x18, 0x30, 0x00],
    # ?
    0x3F: [0x3C, 0x66, 0x0C, 0x18, 0x18, 0x00, 0x18, 0x00],
    # @
    0x40: [0x3C, 0x42, 0x99, 0xA5, 0x99, 0x42, 0x3C, 0x00],
    # Letters A..Z (1970s Arcade Uppercase)
    0x41: [0x18, 0x3C, 0x66, 0x66, 0x7E, 0x66, 0x66, 0x00], # A
    0x42: [0x7C, 0x66, 0x66, 0x7C, 0x66, 0x66, 0x7C, 0x00], # B
    0x43: [0x3C, 0x66, 0x60, 0x60, 0x60, 0x66, 0x3C, 0x00], # C
    0x44: [0x78, 0x6C, 0x66, 0x66, 0x66, 0x6C, 0x78, 0x00], # D
    0x45: [0x7E, 0x60, 0x60, 0x7C, 0x60, 0x60, 0x7E, 0x00], # E
    0x46: [0x7E, 0x60, 0x60, 0x7C, 0x60, 0x60, 0x60, 0x00], # F
    0x47: [0x3C, 0x66, 0x60, 0x6E, 0x66, 0x66, 0x3A, 0x00], # G
    0x48: [0x66, 0x66, 0x66, 0x7E, 0x66, 0x66, 0x66, 0x00], # H
    0x49: [0x3C, 0x18, 0x18, 0x18, 0x18, 0x18, 0x3C, 0x00], # I
    0x4A: [0x1E, 0x0C, 0x0C, 0x0C, 0x0C, 0x6C, 0x38, 0x00], # J
    0x4B: [0x66, 0x6C, 0x78, 0x70, 0x78, 0x6C, 0x66, 0x00], # K
    0x4C: [0x60, 0x60, 0x60, 0x60, 0x60, 0x60, 0x7E, 0x00], # L
    0x4D: [0x63, 0x77, 0x7F, 0x6B, 0x63, 0x63, 0x63, 0x00], # M
    0x4E: [0x66, 0x76, 0x7E, 0x7E, 0x6E, 0x66, 0x66, 0x00], # N
    0x4F: [0x3C, 0x66, 0x66, 0x66, 0x66, 0x66, 0x3C, 0x00], # O
    0x50: [0x7C, 0x66, 0x66, 0x7C, 0x60, 0x60, 0x60, 0x00], # P
    0x51: [0x3C, 0x66, 0x66, 0x66, 0x66, 0x3C, 0x0E, 0x00], # Q
    0x52: [0x7C, 0x66, 0x66, 0x7C, 0x78, 0x6C, 0x66, 0x00], # R
    0x53: [0x3C, 0x66, 0x60, 0x3C, 0x06, 0x66, 0x3C, 0x00], # S
    0x54: [0x7E, 0x18, 0x18, 0x18, 0x18, 0x18, 0x18, 0x00], # T
    0x55: [0x66, 0x66, 0x66, 0x66, 0x66, 0x66, 0x3C, 0x00], # U
    0x56: [0x66, 0x66, 0x66, 0x66, 0x66, 0x3C, 0x18, 0x00], # V
    0x57: [0x63, 0x63, 0x63, 0x6B, 0x7F, 0x77, 0x63, 0x00], # W
    0x58: [0x66, 0x66, 0x3C, 0x18, 0x3C, 0x66, 0x66, 0x00], # X
    0x59: [0x66, 0x66, 0x66, 0x3C, 0x18, 0x18, 0x18, 0x00], # Y
    0x5A: [0x7E, 0x06, 0x0C, 0x18, 0x30, 0x60, 0x7E, 0x00], # Z
    # Punctuation & symbols
    0x5B: [0x3C, 0x30, 0x30, 0x30, 0x30, 0x30, 0x3C, 0x00], # [
    0x5C: [0xC0, 0x60, 0x30, 0x18, 0x0C, 0x06, 0x03, 0x00], # \
    0x5D: [0x3C, 0x0C, 0x0C, 0x0C, 0x0C, 0x0C, 0x3C, 0x00], # ]
    0x5E: [0x18, 0x3C, 0x66, 0x00, 0x00, 0x00, 0x00, 0x00], # ^
    0x5F: [0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xFF, 0x00], # _ (Floor Line)
}

def render_shaded_font():
    """Populates tiles 32..95 with 3D drop-shadowed arcade glyphs."""
    for ch, rows in FONT_GLYPHS.items():
        if ch == 0x20:
            continue # Space is fully transparent
        # 1st pass: plot drop shadow at (+1, +1) in Dark Gray (Color 7)
        for y, row_bits in enumerate(rows):
            for x in range(8):
                if (row_bits >> (7 - x)) & 1:
                    set_pixel(ch, x + 1, y + 1, 7) # Drop shadow
        # 2nd pass: plot primary stroke in White (Color 1)
        for y, row_bits in enumerate(rows):
            for x in range(8):
                if (row_bits >> (7 - x)) & 1:
                    set_pixel(ch, x, y, 1) # Foreground white

def render_game_icons():
    """
    Renders custom game icons:
    Tile 0x10: Mini-tank lives icon (8x8, Arcade Green Color 3, White barrel Color 1, Shadow Color 7)
    Tile 0x11: Squid icon (8x8, Magenta Color 6/7, White eyes Color 1)
    Tile 0x12: Crab icon (8x8, Yellow Color 2/5, White eyes Color 1)
    Tile 0x13: Octopus icon (8x8, Green Color 3, White eyes Color 1)
    Tile 0x14: UFO icon (8x8, Red Color 4, Yellow lights Color 2)
    Tile 0x15: Solid base line tile (8x8, Green Color 3)
    """
    # --- Tile 0x10: Mini-Tank Lives Icon ---
    # . . . 1 . . . .
    # . . 3 3 3 . . .
    # . 3 3 3 3 3 . .
    # 3 3 3 3 3 3 3 .
    # 3 3 3 3 3 3 3 .
    # 7 7 7 7 7 7 7 .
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
                set_pixel(0x7E, x, y, mini_tank[y][x]) # Alternate mapping

    # --- Tile 0x11: Squid HUD Icon ---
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

    # --- Tile 0x12: Crab HUD Icon ---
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

    # --- Tile 0x13: Octopus HUD Icon ---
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

    # --- Tile 0x14: Mystery UFO HUD Icon ---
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

    # --- Tile 0x15: Floor Line Tile ---
    for x in range(8):
        set_pixel(0x15, x, 6, 3) # Green line
        set_pixel(0x15, x, 7, 7) # Dark shadow

def render_hardware_sprites():
    """
    Renders 4bpp hardware sprite tiles (using Palette 2):
    Tiles 128..131: 16x16 Melded Player Tank (Group 0)
    Tiles 132..135: 16x16 Melded Mystery UFO (Group 1)
    Tile 136: Player Missile
    Tiles 137..139: Invader Missile Rolling (3 frames)
    Tiles 140..142: Invader Missile Plunger (3 frames)
    Tiles 143..145: Invader Missile Squiggly (3 frames)
    Tiles 146..149: 16x16 Melded Tank Explosion
    """
    # -------------------------------------------------------------------------
    # 1. 16x16 Melded Player Tank
    # Top-Left: Tile 128, Top-Right: Tile 129
    # Bot-Left: Tile 130, Bot-Right: Tile 131
    # -------------------------------------------------------------------------
    tank_16x16 = [
        [0,0,0,0,0,0,0,1, 1,0,0,0,0,0,0,0], # Row 0: Cannon tip (White)
        [0,0,0,0,0,0,0,6, 6,0,0,0,0,0,0,0], # Row 1: Cannon shaft (Cyan)
        [0,0,0,0,0,0,0,6, 6,0,0,0,0,0,0,0], # Row 2: Cannon shaft
        [0,0,0,0,0,0,10,3, 3,10,0,0,0,0,0,0], # Row 3: Cupola (Lime/Green)
        [0,0,0,0,0,10,3,3, 3,3,10,0,0,0,0,0], # Row 4: Cupola base
        [0,0,0,0,3,3,3,3,  3,3,3,3,0,0,0,0], # Row 5: Upper hull
        [0,0,0,3,3,3,3,3,  3,3,3,3,3,0,0,0], # Row 6: Upper hull
        [0,0,3,3,3,3,3,3,  3,3,3,3,3,3,0,0], # Row 7: Upper hull
        # --- Bottom half (Tiles 130, 131) ---
        [0,3,3,3,3,3,3,3,  3,3,3,3,3,3,3,0], # Row 8: Main chassis
        [3,3,3,3,3,3,3,3,  3,3,3,3,3,3,3,3], # Row 9: Main chassis (16px)
        [3,3,3,3,3,3,3,3,  3,3,3,3,3,3,3,3], # Row 10: Main chassis
        [3,3,3,3,3,3,3,3,  3,3,3,3,3,3,3,3], # Row 11: Main chassis
        [9,9,9,9,9,9,9,9,  9,9,9,9,9,9,9,9], # Row 12: Treads (Steel Blue)
        [9,1,9,9,1,9,9,1,  9,9,1,9,9,1,9,9], # Row 13: Wheels / tread pins
        [9,9,9,9,9,9,9,9,  9,9,9,9,9,9,9,9], # Row 14: Treads bottom
        [0,0,0,0,0,0,0,0,  0,0,0,0,0,0,0,0], # Row 15: Ground clearance
    ]
    for y in range(16):
        for x in range(16):
            c = tank_16x16[y][x]
            if c:
                if y < 8 and x < 8:
                    set_pixel(128, x, y, c)
                elif y < 8 and x >= 8:
                    set_pixel(129, x - 8, y, c)
                elif y >= 8 and x < 8:
                    set_pixel(130, x, y - 8, c)
                else:
                    set_pixel(131, x - 8, y - 8, c)

    # -------------------------------------------------------------------------
    # 2. 16x16 Melded Mystery UFO (Red hull, Yellow/Cyan lights)
    # Top-Left: Tile 132, Top-Right: Tile 133
    # Bot-Left: Tile 134, Bot-Right: Tile 135
    # -------------------------------------------------------------------------
    ufo_16x16 = [
        [0,0,0,0,0,0,0,0,  0,0,0,0,0,0,0,0], # Row 0
        [0,0,0,0,0,0,0,0,  0,0,0,0,0,0,0,0], # Row 1
        [0,0,0,0,0,1,1,1,  1,1,1,0,0,0,0,0], # Row 2: Dome reflection
        [0,0,0,0,7,7,7,7,  7,7,7,7,0,0,0,0], # Row 3: Cockpit dome (Magenta)
        [0,0,0,2,2,2,2,2,  2,2,2,2,2,0,0,0], # Row 4: Saucer slope
        [0,0,2,2,2,2,2,2,  2,2,2,2,2,2,0,0], # Row 5: Saucer slope
        [0,2,2,2,2,2,2,2,  2,2,2,2,2,2,2,0], # Row 6: Saucer rim
        [2,2,8,2,2,8,2,2,  2,2,8,2,2,8,2,2], # Row 7: Upper rim lights
        # --- Bottom half (Tiles 134, 135) ---
        [2,5,2,6,2,5,2,6,  2,5,2,6,2,5,2,2], # Row 8: Porthole lights (Yellow/Cyan)
        [2,2,2,2,2,2,2,2,  2,2,2,2,2,2,2,2], # Row 9: Lower rim
        [0,2,2,2,2,2,2,2,  2,2,2,2,2,2,2,0], # Row 10: Inward slope
        [0,0,2,2,2,2,2,2,  2,2,2,2,2,2,0,0], # Row 11: Inward slope
        [0,0,0,8,0,0,8,0,  0,8,0,0,8,0,0,0], # Row 12: Thrusters (Orange)
        [0,0,0,0,0,0,0,0,  0,0,0,0,0,0,0,0], # Row 13
        [0,0,0,0,0,0,0,0,  0,0,0,0,0,0,0,0], # Row 14
        [0,0,0,0,0,0,0,0,  0,0,0,0,0,0,0,0], # Row 15
    ]
    for y in range(16):
        for x in range(16):
            c = ufo_16x16[y][x]
            if c:
                if y < 8 and x < 8:
                    set_pixel(132, x, y, c)
                elif y < 8 and x >= 8:
                    set_pixel(133, x - 8, y, c)
                elif y >= 8 and x < 8:
                    set_pixel(134, x, y - 8, c)
                else:
                    set_pixel(135, x - 8, y - 8, c)

    # -------------------------------------------------------------------------
    # 3. Player Missile (Tile 136: 8x8 Laser beam)
    # -------------------------------------------------------------------------
    for y in range(8):
        set_pixel(136, 3, y, 6) # Cyan fringe
        set_pixel(136, 4, y, 1) # Pure white core

    # -------------------------------------------------------------------------
    # 4. Invader Missile Type 0: Rolling (Tiles 137..139)
    # -------------------------------------------------------------------------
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

    # -------------------------------------------------------------------------
    # 5. Invader Missile Type 1: Plunger (Tiles 140..142)
    # -------------------------------------------------------------------------
    for frame_idx in range(3):
        t_idx = 140 + frame_idx
        # Vertical shaft
        for y in range(8):
            set_pixel(t_idx, 3, y, 1)
        # Moving plunger head
        head_y = (frame_idx * 2 + 1) % 7
        set_pixel(t_idx, 2, head_y, 2) # Red head
        set_pixel(t_idx, 3, head_y, 1) # White center
        set_pixel(t_idx, 4, head_y, 2)

    # -------------------------------------------------------------------------
    # 6. Invader Missile Type 2: Squiggly (Tiles 143..145)
    # -------------------------------------------------------------------------
    for frame_idx in range(3):
        t_idx = 143 + frame_idx
        for y in range(8):
            phase = (y + frame_idx) % 4
            x = 3 if phase in (0, 1) else 4
            set_pixel(t_idx, x, y, 6) # Cyan bolt
            set_pixel(t_idx, x - 1 if x == 4 else x + 1, y, 1) # White glow

# -----------------------------------------------------------------------------
# 4. Planar Tile RAM Packing (Banks 4..7)
# -----------------------------------------------------------------------------
def pack_planar_tiles():
    """
    Packs 256 tiles (8x8 at 4bpp) across the 4 planar Tile RAM banks:
    Bank 4: Bitplane 0 (bytes 0..2047 of font.bin)
    Bank 5: Bitplane 1 (bytes 2048..4095 of font.bin)
    Bank 6: Bitplane 2 (bytes 0..2047 of tiles.bin)
    Bank 7: Bitplane 3 (bytes 2048..4095 of tiles.bin)

    RTL tile row transformer:
      Pixel 0 (leftmost) = bit 7
      Pixel 7 (rightmost) = bit 0
    """
    bank4 = bytearray(2048)
    bank5 = bytearray(2048)
    bank6 = bytearray(2048)
    bank7 = bytearray(2048)

    for t in range(256):
        for y in range(8):
            byte_idx = t * 8 + y
            b0 = 0
            b1 = 0
            b2 = 0
            b3 = 0
            for x in range(8):
                color = tiles_pixels[t][y * 8 + x] & 0x0F
                bit_pos = 7 - x # Screen left is bit 7
                if color & 1: b0 |= (1 << bit_pos)
                if color & 2: b1 |= (1 << bit_pos)
                if color & 4: b2 |= (1 << bit_pos)
                if color & 8: b3 |= (1 << bit_pos)
            bank4[byte_idx] = b0
            bank5[byte_idx] = b1
            bank6[byte_idx] = b2
            bank7[byte_idx] = b3

    font_bin = bank4 + bank5   # 4096 bytes ($A2:0x0000)
    tiles_bin = bank6 + bank7  # 4096 bytes ($A3:0x0000)
    return font_bin, tiles_bin

# -----------------------------------------------------------------------------
# 5. Main Generator Driver
# -----------------------------------------------------------------------------
def main():
    parser = argparse.ArgumentParser(description="Generate genuine VC83 Space Invaders assets")
    parser.add_argument("--outdir", required=True, help="Directory to save asset binaries")
    args = parser.parse_args()

    os.makedirs(args.outdir, exist_ok=True)

    print("Generating VC83 Space Invaders Artwork & Assets...")

    # 1. Palettes
    palettes_bin = build_palettes()
    palettes_path = os.path.join(args.outdir, "palettes.bin")
    with open(palettes_path, "wb") as f:
        f.write(palettes_bin)
    print(f"  [+] Palettes: {palettes_path} ({len(palettes_bin)} bytes)")

    # 2. Font, Icons & Sprites
    render_shaded_font()
    render_game_icons()
    render_hardware_sprites()
    font_bin, tiles_bin = pack_planar_tiles()

    font_path = os.path.join(args.outdir, "font.bin")
    with open(font_path, "wb") as f:
        f.write(font_bin)
    print(f"  [+] Font & HUD: {font_path} ({len(font_bin)} bytes)")

    tiles_path = os.path.join(args.outdir, "tiles.bin")
    with open(tiles_path, "wb") as f:
        f.write(tiles_bin)
    print(f"  [+] Sprites: {tiles_path} ({len(tiles_bin)} bytes)")

    print("Asset generation complete successfully.")

if __name__ == "__main__":
    main()
