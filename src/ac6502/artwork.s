; ==============================================================================
; ac6502/artwork.s - AC6502 PICOVDP Palettes, Font, Sprites, & Shield Templates
; ==============================================================================

.segment "RODATA"

; Include generated PICOVDP palettes, twinkle tables, font tiles, and sprite patterns
.include "ac6502_assets.inc"

; 2bpp Bunker Shield Template (24 Pixels Wide = 6 Bytes x 16 Rows = 96 Bytes)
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

; Staggered phase offset for Sub-palette 1 starfield colors 1..15
star_phase_table:
        .byte   0, 3, 7, 11, 2, 6, 10, 14, 1, 5, 9, 13, 4, 8, 12

.segment "CODE"
artwork_init:
        rts
