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

; --- Palette 1: Layer 1 Shields 2bpp ($DA00) ---
palette_1_data:
        .word   $0000               ; Color 0: Transparent (Eroded crater background)
        .word   $01C0               ; Color 1: Dark Green Shadow
        .word   $03E0               ; Color 2: Classic Arcade Green
        .word   $3FE0               ; Color 3: Highlight Lime Green
        .res    (256 - 4) * 2, 0

; --- Palette 2: Layer 2 Invaders & Hardware Sprites 4bpp ($DC00) ---
palette_2_data:
        .word   $0000               ; Color 0: Transparent
        .word   $7FFF               ; Color 1: Pure White (Eyes, player laser, sparks)
        .word   $7C00               ; Color 2: Arcade Red (Mystery UFO body, alien missiles)
        .word   $03E0               ; Color 3: Arcade Green (Player Tank, Octopus body)
        .word   $001F               ; Color 4: Arcade Blue (Alien missile trail)
        .word   $7FE0               ; Color 5: Bright Yellow (Crab body, explosion sparks)
        .word   $03FF               ; Color 6: Cyan (Player Tank cannon, Squid accent)
        .word   $7C1F               ; Color 7: Magenta/Purple (Squid body, UFO trim)
        .word   $7E00               ; Color 8: Bright Orange (Crab accents, UFO lights)
        .word   $3EEF               ; Color 9: Steel Blue (Tank treads, Octopus eyes)
        .word   $33E6               ; Color 10: Lime Green (Tank highlights, Octopus highlights)
        .word   $7DCE               ; Color 11: Coral/Pink (Squid tentacles, explosion fire)
        .word   $5294               ; Color 12: Mechanical Gray
        .word   $6A5F               ; Color 13: Lavender (Squid details)
        .word   $7F00               ; Color 14: Amber Gold (Explosion flash)
        .word   $7FFF               ; Color 15: Intense White Highlight
        .res    (256 - 16) * 2, 0

; --- Palette 3: Layer 3 Starfield 4bpp ($DE00) ---
palette_3_data:
        .word   $0000               ; Color 0: Deep Space Black
        .word   $5294               ; Color 1: Dim White Star
        .word   $6B5A               ; Color 2: Medium White Star
        .word   $7FFF               ; Color 3: Brilliant White Star
        .word   $2A1C               ; Color 4: Dim Blue Star
        .word   $3F1F               ; Color 5: Bright Cyan Star
        .word   $49DF               ; Color 6: Blue-Violet Star
        .word   $6308               ; Color 7: Dim Yellow Star
        .word   $7FE8               ; Color 8: Golden Star
        .word   $7EC6               ; Color 9: Amber Star
        .word   $6108               ; Color 10: Dim Red Dwarf
        .word   $7D8A               ; Color 11: Red Giant
        .word   $7E06               ; Color 12: Orange Star
        .word   $4118               ; Color 13: Dim Violet Star
        .word   $699F               ; Color 14: Radiant Magenta Star
        .word   $7FFC               ; Color 15: Diamond White Star
        .res    (256 - 16) * 2, 0

; ==============================================================================
; 2. 4bpp Invader Bitmaps (12 Logical Pixels Wide x 8 Rows High = 48 Bytes)
; ==============================================================================

; --- Type 0: Top Row Squid (30 Points) ---
; Frame 0 (tentacles spread)
invader_squid_f0:
        .byte   $00, $00, $77, $77, $00, $00    ; Row 0
        .byte   $00, $07, $77, $77, $70, $00    ; Row 1
        .byte   $00, $77, $77, $77, $77, $00    ; Row 2
        .byte   $00, $77, $17, $71, $77, $00    ; Row 3 (eyes: white $1)
        .byte   $00, $77, $77, $77, $77, $00    ; Row 4
        .byte   $00, $00, $B0, $0B, $00, $00    ; Row 5 (tentacles: pink $B)
        .byte   $00, $0B, $0B, $B0, $B0, $00    ; Row 6
        .byte   $00, $B0, $B0, $0B, $0B, $00    ; Row 7

; Frame 1 (tentacles together)
invader_squid_f1:
        .byte   $00, $00, $77, $77, $00, $00    ; Row 0
        .byte   $00, $07, $77, $77, $70, $00    ; Row 1
        .byte   $00, $77, $77, $77, $77, $00    ; Row 2
        .byte   $00, $77, $17, $71, $77, $00    ; Row 3
        .byte   $00, $77, $77, $77, $77, $00    ; Row 4
        .byte   $00, $0B, $B0, $0B, $B0, $00    ; Row 5
        .byte   $00, $B0, $0B, $B0, $0B, $00    ; Row 6
        .byte   $00, $0B, $00, $00, $B0, $00    ; Row 7

; --- Type 1: Middle Rows Crab (20 Points) ---
; Frame 0 (legs down)
invader_crab_f0:
        .byte   $00, $80, $00, $08, $00, $00    ; Row 0
        .byte   $00, $08, $00, $80, $00, $00    ; Row 1
        .byte   $00, $55, $55, $55, $50, $00    ; Row 2 (body: yellow $5)
        .byte   $05, $51, $55, $51, $55, $00    ; Row 3 (eyes: white $1)
        .byte   $05, $55, $55, $55, $55, $00    ; Row 4
        .byte   $80, $55, $55, $55, $08, $00    ; Row 5 (claws: orange $8)
        .byte   $80, $80, $00, $08, $08, $00    ; Row 6
        .byte   $00, $08, $80, $88, $00, $00    ; Row 7

; Frame 1 (legs up)
invader_crab_f1:
        .byte   $00, $80, $00, $08, $00, $00    ; Row 0
        .byte   $80, $08, $00, $80, $08, $00    ; Row 1
        .byte   $80, $55, $55, $55, $08, $00    ; Row 2
        .byte   $55, $51, $55, $51, $55, $50    ; Row 3
        .byte   $55, $55, $55, $55, $55, $50    ; Row 4
        .byte   $00, $55, $55, $55, $50, $00    ; Row 5
        .byte   $00, $08, $00, $80, $00, $00    ; Row 6
        .byte   $00, $80, $00, $08, $00, $00    ; Row 7

; --- Type 2: Bottom Rows Octopus (10 Points) ---
; Frame 0 (tentacles spread)
invader_octo_f0:
        .byte   $00, $00, $33, $33, $00, $00    ; Row 0
        .byte   $00, $33, $33, $33, $33, $00    ; Row 1
        .byte   $03, $33, $33, $33, $33, $30    ; Row 2 (body: green $3)
        .byte   $03, $35, $53, $35, $53, $30    ; Row 3 (eyes: yellow $5)
        .byte   $03, $33, $33, $33, $33, $30    ; Row 4
        .byte   $00, $99, $00, $00, $99, $00    ; Row 5 (tentacles: steel blue $9)
        .byte   $09, $90, $99, $99, $09, $90    ; Row 6
        .byte   $90, $90, $00, $00, $09, $09    ; Row 7

; Frame 1 (tentacles together)
invader_octo_f1:
        .byte   $00, $00, $33, $33, $00, $00    ; Row 0
        .byte   $00, $33, $33, $33, $33, $00    ; Row 1
        .byte   $03, $33, $33, $33, $33, $30    ; Row 2
        .byte   $03, $35, $53, $35, $53, $30    ; Row 3
        .byte   $03, $33, $33, $33, $33, $30    ; Row 4
        .byte   $00, $03, $33, $33, $30, $00    ; Row 5
        .byte   $00, $99, $00, $00, $99, $00    ; Row 6
        .byte   $09, $90, $00, $00, $09, $90    ; Row 7

; --- Invader Explosion Frames (3-Frame Expanding Starburst) ---
; Frame 0: Bright inner core flash
invader_explosion_f0:
        .byte   $00, $00, $00, $00, $00, $00    ; Row 0
        .byte   $00, $05, $10, $01, $50, $00    ; Row 1
        .byte   $00, $51, $15, $51, $15, $00    ; Row 2
        .byte   $05, $11, $11, $11, $11, $50    ; Row 3 (Intense white/yellow core)
        .byte   $05, $11, $11, $11, $11, $50    ; Row 4
        .byte   $00, $51, $15, $51, $15, $00    ; Row 5
        .byte   $00, $05, $10, $01, $50, $00    ; Row 6
        .byte   $00, $00, $00, $00, $00, $00    ; Row 7

; Frame 1: Expanding starburst
invader_explosion:
invader_explosion_f1:
        .byte   $00, $20, $00, $00, $02, $00    ; Row 0 (Red sparks $2)
        .byte   $08, $01, $00, $00, $10, $80    ; Row 1 (Orange $8, White $1)
        .byte   $00, $81, $50, $05, $18, $00    ; Row 2 (Yellow $5)
        .byte   $21, $55, $11, $11, $55, $12    ; Row 3 (Expanding blast)
        .byte   $21, $55, $11, $11, $55, $12    ; Row 4
        .byte   $00, $81, $50, $05, $18, $00    ; Row 5
        .byte   $08, $01, $00, $00, $10, $80    ; Row 6
        .byte   $00, $20, $00, $00, $02, $00    ; Row 7

; Frame 2: Dissipating outer sparks & embers
invader_explosion_f2:
        .byte   $20, $08, $02, $20, $80, $02    ; Row 0 (Outer embers)
        .byte   $05, $00, $80, $08, $00, $50    ; Row 1
        .byte   $80, $20, $00, $00, $02, $08    ; Row 2 (Hollow center)
        .byte   $02, $00, $00, $00, $00, $20    ; Row 3
        .byte   $02, $00, $00, $00, $00, $20    ; Row 4
        .byte   $80, $20, $00, $00, $02, $08    ; Row 5
        .byte   $05, $00, $80, $08, $00, $50    ; Row 6
        .byte   $20, $08, $02, $20, $80, $02    ; Row 7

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
