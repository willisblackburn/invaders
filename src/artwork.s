; ==============================================================================
; src/artwork.s - Palettes, Custom Arcade Font, Bitmaps, and Sprite Patterns
; ==============================================================================

; Tile index equates for font, icons, and hardware sprites
TILE_SPACE              = $20
TILE_MINI_TANK          = $10
TILE_ICON_SQUID         = $11
TILE_ICON_CRAB          = $12
TILE_ICON_OCTO          = $13
TILE_ICON_UFO           = $14
TILE_FLOOR_LINE         = $15

; Hardware Sprites (Tiles 128..255)
TILE_TANK_TL            = 128
TILE_TANK_TR            = 129
TILE_TANK_BL            = 130
TILE_TANK_BR            = 131

TILE_UFO_TL             = 132
TILE_UFO_TR             = 133
TILE_UFO_BL             = 134
TILE_UFO_BR             = 135

TILE_PLAYER_MISSILE     = 136
TILE_INV_MISSILE_BASE   = 137       ; 137..139: Rolling, 140..142: Plunger, 143..145: Squiggly

artwork_init:
        rts

; ==============================================================================
; 1. RGB555 Color Palettes (256 words each = 512 bytes per palette)
; ==============================================================================

; --- Palette 0: Layer 0 HUD & Shaded Arcade Font ($D800) ---
palette_0_data:
        .word   $0000               ; Color 0: Transparent Black
        .word   $7FFF               ; Color 1: Pure White (Primary Font Face)
        .word   $7FE0               ; Color 2: Arcade Yellow (Headers, High-Score)
        .word   $03E0               ; Color 3: Arcade Green (Mini-tank lives, floor)
        .word   $7C00               ; Color 4: Arcade Red (UFO icon, warnings)
        .word   $03FF               ; Color 5: Bright Cyan (Wave & credit text)
        .word   $7C1F               ; Color 6: Magenta (Accent bevel)
        .word   $2108               ; Color 7: Dark Gray Drop Shadow (3D font shading)
        .word   $39CE               ; Color 8: Medium Gray Shadow
        .word   $7E00               ; Color 9: Orange
        .word   $3FEA               ; Color 10: Lime Highlight
        .word   $7E8F               ; Color 11: Peach
        .word   $4A3C               ; Color 12: Light Slate
        .word   $621F               ; Color 13: Lavender
        .word   $7F48               ; Color 14: Warm Gold
        .word   $7FFF               ; Color 15: Bright White Highlight
        .res    (256 - 16) * 2, 0

; --- Palette 1: Layer 1 Shields (0..3) & Layer 3 Starfield (16..31) ($DA00) ---
palette_1_data:
        .word   $0000               ; Color 0: Transparent (Eroded crater background)
        .word   $01C0               ; Color 1: Dark Green Shadow
        .word   $03E0               ; Color 2: Classic Arcade Green
        .word   $3FE0               ; Color 3: Highlight Lime Green
        .res    12 * 2, 0           ; Colors 4..15 unused
        ; Colors 16..31: Layer 3 Starfield (L_COLOR_SHIFT = 16)
        .word   $0000               ; Color 16: Deep Space Black
        .word   $5294               ; Color 17: Dim White Star
        .word   $6B5A               ; Color 18: Medium White Star
        .word   $7FFF               ; Color 19: Brilliant White Star
        .word   $2A1C               ; Color 20: Dim Blue Star
        .word   $3F1F               ; Color 21: Bright Cyan Star
        .word   $49DF               ; Color 22: Blue-Violet Star
        .word   $6308               ; Color 23: Dim Yellow Star
        .word   $7FE8               ; Color 24: Golden Star
        .word   $7EC6               ; Color 25: Amber Star
        .word   $6108               ; Color 26: Dim Red Dwarf
        .word   $7D8A               ; Color 27: Red Giant
        .word   $7E06               ; Color 28: Orange Star
        .word   $4118               ; Color 29: Dim Violet Star
        .word   $699F               ; Color 30: Radiant Magenta Star
        .word   $7FFC               ; Color 31: Diamond White Star
        .res    (256 - 32) * 2, 0

; --- Palettes 2 & 3 and 4bpp Invader/Explosion Bitmaps (generated from assets/invaders.png & assets/sprites.png) ---
.include "invaders_bitmaps.inc"

; --- Invader Blank / Erase Buffer (48 Bytes of Zeros) ---
invader_blank:
        .res    48, 0

; Invader Frame Lookup Table
invader_frame_ptrs:
        .word   invader_squid_f0    ; Type 0, Frame 0
        .word   invader_squid_f1    ; Type 0, Frame 1
        .word   invader_crab_f0     ; Type 1, Frame 0
        .word   invader_crab_f1     ; Type 1, Frame 1
        .word   invader_octo_f0     ; Type 2, Frame 0
        .word   invader_octo_f1     ; Type 2, Frame 1
        .word   invader_explosion_f0 ; Index 6: Explosion Frame 0
        .word   invader_explosion_f1 ; Index 7: Explosion Frame 1
        .word   invader_explosion_f2 ; Index 8: Explosion Frame 2
        .word   invader_blank        ; Index 9: Blank (Erase)

; 55-slot Invader Type Map (11 cols x 5 rows: Row 0=Squid, Rows 1-2=Crab, Rows 3-4=Octopus)
invader_type_table:
        .byte   0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0     ; Row 0: Squid (30 pts)
        .byte   1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1     ; Row 1: Crab (20 pts)
        .byte   1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1     ; Row 2: Crab (20 pts)
        .byte   2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2     ; Row 3: Octopus (10 pts)
        .byte   2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2     ; Row 4: Octopus (10 pts)

; ==============================================================================
; 3. 2bpp Bunker Shield Template (24 Pixels Wide = 6 Bytes x 16 Rows = 96 Bytes)
; ==============================================================================
; Colors: 0=Transparent, 1=Dark Shadow ($55), 2=Green ($AA), 3=Highlight ($FF)
shield_bunker_template:
        .byte   $00, $FF, $FF, $FF, $FF, $00    ; Row 0 (Top highlight, 16px wide)
        .byte   $0F, $FF, $FF, $FF, $FF, $F0    ; Row 1 (Highlight slope, 20px wide)
        .byte   $FF, $FF, $FF, $FF, $FF, $FF    ; Row 2 (Full width 24px)
        .byte   $AA, $AA, $AA, $AA, $AA, $AA    ; Row 3 (Classic arcade green)
        .byte   $AA, $AA, $AA, $AA, $AA, $AA    ; Row 4
        .byte   $AA, $AA, $AA, $AA, $AA, $AA    ; Row 5
        .byte   $AA, $AA, $AA, $AA, $AA, $AA    ; Row 6
        .byte   $AA, $AA, $AA, $AA, $AA, $AA    ; Row 7
        .byte   $AA, $AA, $AA, $AA, $AA, $AA    ; Row 8
        .byte   $AA, $AA, $00, $00, $AA, $AA    ; Row 9 (Archway cutout in center)
        .byte   $AA, $AA, $00, $00, $AA, $AA    ; Row 10
        .byte   $AA, $AA, $00, $00, $AA, $AA    ; Row 11
        .byte   $AA, $AA, $00, $00, $AA, $AA    ; Row 12
        .byte   $AA, $AA, $00, $00, $AA, $AA    ; Row 13
        .byte   $AA, $AA, $00, $00, $AA, $AA    ; Row 14
        .byte   $55, $55, $00, $00, $55, $55    ; Row 15 (Bottom shadow)

; ==============================================================================
; 4. Starfield Twinkle Animation Tables (RGB555)
; ==============================================================================
star_twinkle_white:
        .word   $1082, $2104, $3186, $4208, $528A, $630C, $738E, $7FFF
        .word   $738E, $630C, $528A, $4208, $3186, $2104, $1082, $0841

star_twinkle_cyan:
        .word   $0088, $0110, $0198, $0220, $02A8, $0330, $03B8, $03FF
        .word   $03B8, $0330, $02A8, $0220, $0198, $0110, $0088, $0044

star_twinkle_yellow:
        .word   $1080, $2100, $3180, $4200, $5280, $6300, $7380, $7FE0
        .word   $7380, $6300, $5280, $4200, $3180, $2100, $1080, $0840

star_twinkle_red:
        .word   $1000, $2000, $3000, $4000, $5000, $6000, $7000, $7C00
        .word   $7000, $6000, $5000, $4000, $3000, $2000, $1000, $0800

; Staggered phase offset for Palette 3 colors 1..15
star_phase_table:
        .byte   0, 3, 7, 11, 2, 6, 10, 14, 1, 5, 9, 13, 4, 8, 12
