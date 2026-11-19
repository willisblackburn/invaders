; ==============================================================================
; vc83/graphics.s - VCGA Layer Configuration & Display Management
; ==============================================================================

.export graphics_init, graphics_update_starfield, blit_invader
.export graphics_clear_layer2, update_player_sprite, update_ufo_sprite, update_missile_sprites
.export update_explosion_sprites
.export draw_string_l0, draw_string_l0_fg = draw_string_l0, draw_char_l0, clear_l0_rows
.export graphics_hide_gameplay, graphics_show_gameplay

; Invader missile sprite base offset table
im_sprite_table:
        .byte   (SPRITE_INV_MISSILE0 * SPRITE_STRIDE)
        .byte   (SPRITE_INV_MISSILE1 * SPRITE_STRIDE)
        .byte   (SPRITE_INV_MISSILE2 * SPRITE_STRIDE)

; Explosion melded sprite group root byte offsets (Groups 3..6)
exp_sprite_table:
        .byte   (SPRITE_EXP0_ROOT * SPRITE_STRIDE)
        .byte   (SPRITE_EXP1_ROOT * SPRITE_STRIDE)
        .byte   (SPRITE_EXP2_ROOT * SPRITE_STRIDE)
        .byte   (SPRITE_EXP3_ROOT * SPRITE_STRIDE)

; ==============================================================================
; graphics_init - Full VCGA Graphics Subsystem Initialization
; ==============================================================================
graphics_init:
        ; Initialize starfield LFSR and twinkle state in BSS
        stz     star_twinkle_phase
        stz     star_twinkle_timer
        lda     #<$ACE1
        sta     lfsr_state
        lda     #>$ACE1
        sta     lfsr_state+1
        lda     #INITIAL_LIVES
        sta     player_lives

        ; 1. Setup CPU Memory Banking Windows
        lda     #BANK_SHIELDS       ; $81 -> Window A ($A000-$AFFF: Shields VRAM $81000)
        sta     BANK_SELECT_A
        lda     #BANK_VCGA          ; $B0 -> Window D ($D000-$DFFF: VCGA Registers & Palette RAM)
        sta     BANK_SELECT_D

        ; 2. Initialize Bus Accelerator (Mode 0: 8bpp / byte streaming)
        lda     #MODE_8BPP
        sta     MODE

        ; 3. Copy Initial Palette RAM (Palettes 0..3 = 2048 bytes to $D800-$DFFF)
        ldx     #0
@pal_loop:
        lda     palette_0_data + $000, x
        sta     VCGA_PALETTE_BASE + $000, x
        lda     palette_0_data + $100, x
        sta     VCGA_PALETTE_BASE + $100, x
        lda     palette_1_data + $000, x
        sta     VCGA_PALETTE_BASE + $200, x
        lda     palette_1_data + $100, x
        sta     VCGA_PALETTE_BASE + $300, x
        lda     palette_2_data + $000, x
        sta     VCGA_PALETTE_BASE + $400, x
        lda     palette_2_data + $100, x
        sta     VCGA_PALETTE_BASE + $500, x
        lda     palette_3_data + $000, x
        sta     VCGA_PALETTE_BASE + $600, x
        lda     palette_3_data + $100, x
        sta     VCGA_PALETTE_BASE + $700, x
        inx
        bne     @pal_loop

        ; 4. Clear All VCGA Control & Sprite Registers ($D000-$D08A, $D100-$D1FF)
        ; Ensures zero leaked state (L_ATTR_OFFSET, L_MODE, S_COLOR_SHIFT, raster IRQs,
        ; unused layers/sprites, and melded child slots) from any previously run program.
        ldx     #0
@zero_vcga_ctrl:
        stz     VCGA_BASE, x
        inx
        cpx     #$8B                ; $D000..$D08A (Layers 0..3 + Globals)
        bne     @zero_vcga_ctrl

        ldx     #0
@zero_vcga_sprites:
        stz     VCGA_SPRITE_BASE, x ; $D100..$D1FF (All 32 sprites x 8 bytes)
        inx
        bne     @zero_vcga_sprites

        ; VCGA Global Setup ($D080-$D08A)
        stz     VCGA_BG_PALETTE     ; Palette 0
        stz     VCGA_BG_COLOR       ; Color 0 (Black border)
        stz     VCGA_SPRITE_LAYER   ; Sprite group depths under Layer 0
        lda     #$7B                ; Melded Groups 0 (Tank), 1 (UFO), and 3..6 (Explosions)
        sta     VCGA_SPRITE_MELD
        stz     VCGA_IRQ_CTRL       ; Disable scanline raster IRQ
        lda     #$01                ; Acknowledge / clear any latched raster IRQ (W1C)
        sta     VCGA_IRQ_STATUS
        stz     VCGA_IRQ_LINE       ; IRQ scanline = 0
        stz     VCGA_IRQ_LINE+1

        ; 5. Configure Layer 0: Tilemap HUD (40x25, 4bpp, Bank $A2, 2X stretch)
        lda     #<ACTIVE_X
        sta     VCGA_L0_BASE + L_X
        lda     #>ACTIVE_X
        sta     VCGA_L0_BASE + L_X + 1
        lda     #<ACTIVE_Y
        sta     VCGA_L0_BASE + L_Y
        lda     #>ACTIVE_Y
        sta     VCGA_L0_BASE + L_Y + 1
        lda     #<320
        sta     VCGA_L0_BASE + L_WIDTH
        lda     #>320
        sta     VCGA_L0_BASE + L_WIDTH + 1
        lda     #<200
        sta     VCGA_L0_BASE + L_HEIGHT
        lda     #>200
        sta     VCGA_L0_BASE + L_HEIGHT + 1
        lda     #<L0_VRAM_OFFSET
        sta     VCGA_L0_BASE + L_BASE_ADDR
        lda     #>L0_VRAM_OFFSET
        sta     VCGA_L0_BASE + L_BASE_ADDR + 1
        lda     #<L0_BYTE_STRIDE
        sta     VCGA_L0_BASE + L_STRIDE
        lda     #>L0_BYTE_STRIDE
        sta     VCGA_L0_BASE + L_STRIDE + 1
        lda     #LAYER_MODE_TILEMAP
        sta     VCGA_L0_BASE + L_MODE
        lda     #(ATTR_TRANSPARENT | (4 << 4) | (0 << 2) | ATTR_BPP_4)
        sta     VCGA_L0_BASE + L_ATTR
        lda     #STRETCH_2X
        sta     VCGA_L0_BASE + L_STRETCH
        stz     VCGA_L0_BASE + L_COLOR_SHIFT
        stz     VCGA_L0_BASE + L_HSCROLL
        stz     VCGA_L0_BASE + L_VSCROLL
        stz     VCGA_L0_BASE + L_ATTR_OFFSET
        stz     VCGA_L0_BASE + L_ATTR_OFFSET + 1

        ; Clear full Layer 0 VRAM tilemap (4096 bytes at $80:0000) with Space ($20)
        set_dst_ptr L0_VRAM_OFFSET, $80
        lda     #1
        sta     DST_STEP
        stz     DST_STEP+1
        lda     #TILE_SPACE
        ldx     #16                 ; 16 pages x 256 bytes = 4096 bytes
        ldy     #0
@clear_l0:
        sta     DST_DATA_INC
        iny
        bne     @clear_l0
        dex
        bne     @clear_l0

        ; Display Initial HUD Headers on Layer 0
        ; Row 0: SCORE<1> (Col 2), HI-SCORE (Col 16), SCORE<2> (Col 30)
        lda     #<str_score1
        sta     ptr1
        lda     #>str_score1
        sta     ptr1+1
        lda     #2
        ldx     #0
        jsr     draw_string_l0

        lda     #<str_hiscore
        sta     ptr1
        lda     #>str_hiscore
        sta     ptr1+1
        lda     #16
        ldx     #0
        jsr     draw_string_l0

        lda     #<str_score2
        sta     ptr1
        lda     #>str_score2
        sta     ptr1+1
        lda     #30
        ldx     #0
        jsr     draw_string_l0

        ; Row 1: 0000 (Col 4), 0000 (Col 18), 0000 (Col 32)
        lda     #<str_zeros
        sta     ptr1
        lda     #>str_zeros
        sta     ptr1+1
        lda     #4
        ldx     #1
        jsr     draw_string_l0

        lda     #18
        ldx     #1
        jsr     draw_string_l0

        lda     #32
        ldx     #1
        jsr     draw_string_l0

        ; Row 24: Lives Mini-tanks (Col 1)
        jsr     hud_update_lives

        ; 6. Configure Layer 1: Shields 2bpp Bitmap (Y=144..175)
        lda     #<ACTIVE_X
        sta     VCGA_L1_BASE + L_X
        lda     #>ACTIVE_X
        sta     VCGA_L1_BASE + L_X + 1
        lda     #<(ACTIVE_Y + (L1_LOGICAL_Y * 2))
        sta     VCGA_L1_BASE + L_Y
        lda     #>(ACTIVE_Y + (L1_LOGICAL_Y * 2))
        sta     VCGA_L1_BASE + L_Y + 1
        lda     #<320
        sta     VCGA_L1_BASE + L_WIDTH
        lda     #>320
        sta     VCGA_L1_BASE + L_WIDTH + 1
        lda     #<L1_LOGICAL_H
        sta     VCGA_L1_BASE + L_HEIGHT
        lda     #>L1_LOGICAL_H
        sta     VCGA_L1_BASE + L_HEIGHT + 1
        lda     #<L1_VRAM_OFFSET
        sta     VCGA_L1_BASE + L_BASE_ADDR
        lda     #>L1_VRAM_OFFSET
        sta     VCGA_L1_BASE + L_BASE_ADDR + 1
        lda     #<L1_BYTE_STRIDE
        sta     VCGA_L1_BASE + L_STRIDE
        lda     #>L1_BYTE_STRIDE
        sta     VCGA_L1_BASE + L_STRIDE + 1
        lda     #LAYER_MODE_BITMAP
        sta     VCGA_L1_BASE + L_MODE
        lda     #(ATTR_TRANSPARENT | (1 << 2) | ATTR_BPP_2)
        sta     VCGA_L1_BASE + L_ATTR
        lda     #STRETCH_2X
        sta     VCGA_L1_BASE + L_STRETCH
        stz     VCGA_L1_BASE + L_COLOR_SHIFT
        stz     VCGA_L1_BASE + L_HSCROLL
        stz     VCGA_L1_BASE + L_VSCROLL
        stz     VCGA_L1_BASE + L_ATTR_OFFSET
        stz     VCGA_L1_BASE + L_ATTR_OFFSET + 1

        ; Populate Initial 4 Bunker Shapes in Layer 1 VRAM
        jsr     shields_init

        ; 7. Configure Layer 2: Invaders 4bpp Bitmap (Y=28..179)
        lda     #<ACTIVE_X
        sta     VCGA_L2_BASE + L_X
        lda     #>ACTIVE_X
        sta     VCGA_L2_BASE + L_X + 1
        lda     #<(ACTIVE_Y + (L2_LOGICAL_Y * 2))
        sta     VCGA_L2_BASE + L_Y
        lda     #>(ACTIVE_Y + (L2_LOGICAL_Y * 2))
        sta     VCGA_L2_BASE + L_Y + 1
        lda     #<320
        sta     VCGA_L2_BASE + L_WIDTH
        lda     #>320
        sta     VCGA_L2_BASE + L_WIDTH + 1
        lda     #<L2_LOGICAL_H
        sta     VCGA_L2_BASE + L_HEIGHT
        lda     #>L2_LOGICAL_H
        sta     VCGA_L2_BASE + L_HEIGHT + 1
        lda     #<L2_VRAM_OFFSET
        sta     VCGA_L2_BASE + L_BASE_ADDR
        lda     #>L2_VRAM_OFFSET
        sta     VCGA_L2_BASE + L_BASE_ADDR + 1
        lda     #<L2_BYTE_STRIDE
        sta     VCGA_L2_BASE + L_STRIDE
        lda     #>L2_BYTE_STRIDE
        sta     VCGA_L2_BASE + L_STRIDE + 1
        lda     #LAYER_MODE_BITMAP
        sta     VCGA_L2_BASE + L_MODE
        lda     #(ATTR_TRANSPARENT | (2 << 2) | ATTR_BPP_4)
        sta     VCGA_L2_BASE + L_ATTR
        lda     #STRETCH_2X
        sta     VCGA_L2_BASE + L_STRETCH
        stz     VCGA_L2_BASE + L_COLOR_SHIFT
        stz     VCGA_L2_BASE + L_HSCROLL
        stz     VCGA_L2_BASE + L_VSCROLL
        stz     VCGA_L2_BASE + L_ATTR_OFFSET
        stz     VCGA_L2_BASE + L_ATTR_OFFSET + 1

        ; Clear Layer 2 Playfield (24,320 bytes to 0)
        jsr     graphics_clear_layer2

        ; 8. Configure Layer 3: Starfield 4bpp Bitmap (Full Screen 320x200)
        lda     #<ACTIVE_X
        sta     VCGA_L3_BASE + L_X
        lda     #>ACTIVE_X
        sta     VCGA_L3_BASE + L_X + 1
        lda     #<ACTIVE_Y
        sta     VCGA_L3_BASE + L_Y
        lda     #>ACTIVE_Y
        sta     VCGA_L3_BASE + L_Y + 1
        lda     #<320
        sta     VCGA_L3_BASE + L_WIDTH
        lda     #>320
        sta     VCGA_L3_BASE + L_WIDTH + 1
        lda     #<200
        sta     VCGA_L3_BASE + L_HEIGHT
        lda     #>200
        sta     VCGA_L3_BASE + L_HEIGHT + 1
        lda     #<L3_VRAM_OFFSET
        sta     VCGA_L3_BASE + L_BASE_ADDR
        lda     #>L3_VRAM_OFFSET
        sta     VCGA_L3_BASE + L_BASE_ADDR + 1
        lda     #<L3_BYTE_STRIDE
        sta     VCGA_L3_BASE + L_STRIDE
        lda     #>L3_BYTE_STRIDE
        sta     VCGA_L3_BASE + L_STRIDE + 1
        lda     #LAYER_MODE_BITMAP
        sta     VCGA_L3_BASE + L_MODE
        lda     #((1 << 2) | ATTR_BPP_4)
        sta     VCGA_L3_BASE + L_ATTR
        lda     #STRETCH_2X
        sta     VCGA_L3_BASE + L_STRETCH
        lda     #16
        sta     VCGA_L3_BASE + L_COLOR_SHIFT
        stz     VCGA_L3_BASE + L_HSCROLL
        stz     VCGA_L3_BASE + L_VSCROLL
        stz     VCGA_L3_BASE + L_ATTR_OFFSET
        stz     VCGA_L3_BASE + L_ATTR_OFFSET + 1

        ; Clear and procedurally generate Layer 3 Starfield
        jsr     generate_procedural_starfield

        ; 9. Setup Hardware Sprites (0..31) using Palette 3
        ; Initialize Group 0: 16x16 Melded Player Tank (Sprites 0..3)
        lda     #<(ACTIVE_X + (((LOGICAL_WIDTH / 2) - 8) * 2))  ; Initial player X (screen centered = 408)
        sta     VCGA_SPRITE_BASE + (SPRITE_TANK_ROOT * SPRITE_STRIDE) + S_X
        lda     #>(ACTIVE_X + (((LOGICAL_WIDTH / 2) - 8) * 2))
        sta     VCGA_SPRITE_BASE + (SPRITE_TANK_ROOT * SPRITE_STRIDE) + S_X + 1
        lda     #<(ACTIVE_Y + (TANK_LOGICAL_Y * 2))
        sta     VCGA_SPRITE_BASE + (SPRITE_TANK_ROOT * SPRITE_STRIDE) + S_Y
        lda     #>(ACTIVE_Y + (TANK_LOGICAL_Y * 2))
        sta     VCGA_SPRITE_BASE + (SPRITE_TANK_ROOT * SPRITE_STRIDE) + S_Y + 1
        lda     #TILE_TANK_TL
        sta     VCGA_SPRITE_BASE + (SPRITE_TANK_ROOT * SPRITE_STRIDE) + S_TILE
        lda     #(ATTR_TRANSPARENT | (4 << 4) | (3 << 2) | ATTR_BPP_4)
        sta     VCGA_SPRITE_BASE + (SPRITE_TANK_ROOT * SPRITE_STRIDE) + S_ATTR
        lda     #(SPRITE_ENABLE | SPRITE_Z_OVERRIDE | STRETCH_2X)
        sta     VCGA_SPRITE_BASE + (SPRITE_TANK_ROOT * SPRITE_STRIDE) + S_FLAGS
        stz     VCGA_SPRITE_BASE + (SPRITE_TANK_ROOT * SPRITE_STRIDE) + S_COLOR_SHIFT

        ; Children sprites of melded Group 0 (tiles 129, 130, 131)
        lda     #TILE_TANK_TR
        sta     VCGA_SPRITE_BASE + (1 * SPRITE_STRIDE) + S_TILE
        lda     #TILE_TANK_BL
        sta     VCGA_SPRITE_BASE + (2 * SPRITE_STRIDE) + S_TILE
        lda     #TILE_TANK_BR
        sta     VCGA_SPRITE_BASE + (3 * SPRITE_STRIDE) + S_TILE

        ; Initialize Group 1: 16x16 Melded Mystery UFO (Sprites 4..7)
        stz     VCGA_SPRITE_BASE + (SPRITE_UFO_ROOT * SPRITE_STRIDE) + S_X
        stz     VCGA_SPRITE_BASE + (SPRITE_UFO_ROOT * SPRITE_STRIDE) + S_X + 1
        lda     #<(ACTIVE_Y + (UFO_LOGICAL_Y * 2))
        sta     VCGA_SPRITE_BASE + (SPRITE_UFO_ROOT * SPRITE_STRIDE) + S_Y
        lda     #>(ACTIVE_Y + (UFO_LOGICAL_Y * 2))
        sta     VCGA_SPRITE_BASE + (SPRITE_UFO_ROOT * SPRITE_STRIDE) + S_Y + 1
        lda     #TILE_UFO_TL
        sta     VCGA_SPRITE_BASE + (SPRITE_UFO_ROOT * SPRITE_STRIDE) + S_TILE
        lda     #(ATTR_TRANSPARENT | (4 << 4) | (3 << 2) | ATTR_BPP_4)
        sta     VCGA_SPRITE_BASE + (SPRITE_UFO_ROOT * SPRITE_STRIDE) + S_ATTR
        lda     #STRETCH_2X         ; Disabled initially (bit 7 = 0)
        sta     VCGA_SPRITE_BASE + (SPRITE_UFO_ROOT * SPRITE_STRIDE) + S_FLAGS
        stz     VCGA_SPRITE_BASE + (SPRITE_UFO_ROOT * SPRITE_STRIDE) + S_COLOR_SHIFT

        lda     #TILE_UFO_TR
        sta     VCGA_SPRITE_BASE + (5 * SPRITE_STRIDE) + S_TILE
        lda     #TILE_UFO_BL
        sta     VCGA_SPRITE_BASE + (6 * SPRITE_STRIDE) + S_TILE
        lda     #TILE_UFO_BR
        sta     VCGA_SPRITE_BASE + (7 * SPRITE_STRIDE) + S_TILE

        ; Initialize Missiles (Sprites 8..11) — S_X, S_Y, S_COLOR_SHIFT already zeroed
        lda     #TILE_PLAYER_MISSILE
        sta     VCGA_SPRITE_BASE + (SPRITE_PLAYER_MISSILE * SPRITE_STRIDE) + S_TILE
        lda     #(ATTR_TRANSPARENT | (4 << 4) | (3 << 2) | ATTR_BPP_4)
        sta     VCGA_SPRITE_BASE + (SPRITE_PLAYER_MISSILE * SPRITE_STRIDE) + S_ATTR
        lda     #STRETCH_2X
        sta     VCGA_SPRITE_BASE + (SPRITE_PLAYER_MISSILE * SPRITE_STRIDE) + S_FLAGS
        stz     VCGA_SPRITE_BASE + (SPRITE_PLAYER_MISSILE * SPRITE_STRIDE) + S_COLOR_SHIFT

        lda     #TILE_INV_MISSILE_BASE
        sta     VCGA_SPRITE_BASE + (SPRITE_INV_MISSILE0 * SPRITE_STRIDE) + S_TILE
        lda     #(ATTR_TRANSPARENT | (4 << 4) | (3 << 2) | ATTR_BPP_4)
        sta     VCGA_SPRITE_BASE + (SPRITE_INV_MISSILE0 * SPRITE_STRIDE) + S_ATTR
        lda     #STRETCH_2X
        sta     VCGA_SPRITE_BASE + (SPRITE_INV_MISSILE0 * SPRITE_STRIDE) + S_FLAGS
        stz     VCGA_SPRITE_BASE + (SPRITE_INV_MISSILE0 * SPRITE_STRIDE) + S_COLOR_SHIFT

        lda     #(TILE_INV_MISSILE_BASE + 3)
        sta     VCGA_SPRITE_BASE + (SPRITE_INV_MISSILE1 * SPRITE_STRIDE) + S_TILE
        lda     #(ATTR_TRANSPARENT | (4 << 4) | (3 << 2) | ATTR_BPP_4)
        sta     VCGA_SPRITE_BASE + (SPRITE_INV_MISSILE1 * SPRITE_STRIDE) + S_ATTR
        lda     #STRETCH_2X
        sta     VCGA_SPRITE_BASE + (SPRITE_INV_MISSILE1 * SPRITE_STRIDE) + S_FLAGS
        stz     VCGA_SPRITE_BASE + (SPRITE_INV_MISSILE1 * SPRITE_STRIDE) + S_COLOR_SHIFT

        lda     #(TILE_INV_MISSILE_BASE + 6)
        sta     VCGA_SPRITE_BASE + (SPRITE_INV_MISSILE2 * SPRITE_STRIDE) + S_TILE
        lda     #(ATTR_TRANSPARENT | (4 << 4) | (3 << 2) | ATTR_BPP_4)
        sta     VCGA_SPRITE_BASE + (SPRITE_INV_MISSILE2 * SPRITE_STRIDE) + S_ATTR
        lda     #STRETCH_2X
        sta     VCGA_SPRITE_BASE + (SPRITE_INV_MISSILE2 * SPRITE_STRIDE) + S_FLAGS
        stz     VCGA_SPRITE_BASE + (SPRITE_INV_MISSILE2 * SPRITE_STRIDE) + S_COLOR_SHIFT

        ; Initialize Melded Explosion Groups 3..6 (Sprites 12..27)
        ; Remaining unused Sprites 28..31 were already zeroed and disabled above
        ldx     #0
@init_exp_groups:
        ldy     exp_sprite_table, x
        lda     #(ATTR_TRANSPARENT | (4 << 4) | (3 << 2) | ATTR_BPP_4)
        sta     VCGA_SPRITE_BASE + S_ATTR, y
        lda     #STRETCH_2X
        sta     VCGA_SPRITE_BASE + S_FLAGS, y
        lda     #0
        sta     VCGA_SPRITE_BASE + S_COLOR_SHIFT, y
        inx
        cpx     #4
        bne     @init_exp_groups

        ; 10. Initialize 55 Invaders Coordinates and Blit Initial Formation to Layer 2
        jsr     graphics_init_invaders

        rts

; ==============================================================================
; draw_string_l0 - Render Null-Terminated ASCII String to Layer 0 HUD Tilemap
; Inputs: A = Column (0..39), X = Row (0..24), ptr1 = String Address
; ==============================================================================
draw_string_l0:
        pha                             ; Save Column
        txa                             ; Row (0..24)
        sta     MUL_A
        stz     MUL_A+1
        lda     #40                     ; 40 bytes per row
        sta     MUL_B
        stz     MUL_B+1
        pla                             ; Column (0..39)
        sta     MUL_C
        stz     MUL_C+1
        stz     MUL_C+2
        sta     MUL_TO_DST              ; MUL_RESULT -> DST_ADDR[15:0]
        lda     #$80                    ; Segment $80 (VRAM)
        sta     DST_ADDR+2

        lda     #1
        sta     DST_STEP
        stz     DST_STEP+1

        ldy     #0
@str_loop:
        lda     (ptr1), y
        beq     @str_done
        sta     DST_DATA_INC
        iny
        bne     @str_loop
@str_done:
        rts

; ==============================================================================
; draw_char_l0
; Render single character tile to Layer 0 at Column X (0..39), Row Y (0..24)
; Inputs: A = Character / Tile index, X = Column, Y = Row
; ==============================================================================
draw_char_l0:
        pha
        tya
        sta     MUL_A
        stz     MUL_A+1
        lda     #40
        sta     MUL_B
        stz     MUL_B+1
        txa
        sta     MUL_C
        stz     MUL_C+1
        stz     MUL_C+2
        sta     MUL_TO_DST
        lda     #$80
        sta     DST_ADDR+2
        pla
        sta     DST_DATA
        rts

; ==============================================================================
; clear_l0_rows
; Clear Layer 0 rows A to X (inclusive) with TILE_SPACE ($20)
; Inputs: A = start row (0..24), X = end row (0..24)
; ==============================================================================
clear_l0_rows:
        sta     scratch_byte            ; Save start_row
        sta     MUL_A
        stz     MUL_A+1
        lda     #40
        sta     MUL_B
        stz     MUL_B+1
        stz     MUL_C
        stz     MUL_C+1
        stz     MUL_C+2
        sta     MUL_TO_DST              ; DST_ADDR = start_row * 40
        lda     #$80                    ; Segment $80 (VRAM)
        sta     DST_ADDR+2

        lda     #1
        sta     DST_STEP
        stz     DST_STEP+1

        ; Count = (end_row - start_row + 1) * 40
        txa                             ; A = end_row
        sec
        sbc     scratch_byte            ; A = end_row - start_row
        inc                             ; A = end_row - start_row + 1
        sta     MUL_A
        stz     MUL_A+1
        lda     #40
        sta     MUL_B
        stz     MUL_B+1
        stz     MUL_C
        stz     MUL_C+1
        stz     MUL_C+2
        lda     MUL_RESULT
        sta     tmp1
        lda     MUL_RESULT+1
        sta     tmp1+1

        ldx     #TILE_SPACE             ; X = $20 (Preserved across loop iterations!)
@clear_loop:
        stx     DST_DATA_INC            ; Write TILE_SPACE to VRAM via Bus Accelerator
        lda     tmp1
        bne     :+
        dec     tmp1+1
:       dec     tmp1
        lda     tmp1
        ora     tmp1+1
        bne     @clear_loop
        rts

; ==============================================================================
; generate_procedural_starfield - Populate Layer 3 VRAM with Star Pattern
; ==============================================================================
generate_procedural_starfield:
        ; 1. Clear Layer 3 VRAM ($8000..$FD1F = 32,000 bytes)
        set_dst_ptr L3_VRAM_OFFSET, $80
        lda     #1
        sta     DST_STEP
        stz     DST_STEP+1
        lda     #0
        ldx     #125                    ; 125 pages x 256 bytes = 32,000 bytes
        ldy     #0
@clear_l3:
        sta     DST_DATA_INC
        iny
        bne     @clear_l3
        dex
        bne     @clear_l3

        ; 2. Procedurally scatter ~180 stars across lines 4..195
        lda     #4
        sta     tmp_y                   ; Y coordinate (4..195)
@star_gen_loop:
        jsr     lfsr_next               ; 16-bit pseudo-random value

        ; X byte offset: lfsr_state[7:0] modulo 160 (0..159)
        lda     lfsr_state
@mod160:
        cmp     #160
        bcc     @mod160_done
        sbc     #160
        jmp     @mod160
@mod160_done:
        sta     tmp_x                   ; X byte offset in line

        ; Star Color: (lfsr_state[11:8] modulo 15) + 1 (1..15)
        lda     lfsr_state+1
        and     #$0F
@mod15:
        cmp     #15
        bcc     @mod15_done
        sbc     #15
        jmp     @mod15
@mod15_done:
        inc                             ; 1..15
        sta     scratch_byte

        ; Address = $8000 + (tmp_y * 160) + tmp_x
        lda     tmp_y
        sta     MUL_A
        stz     MUL_A+1
        lda     #<160
        sta     MUL_B
        stz     MUL_B+1
        clc
        lda     #<L3_VRAM_OFFSET
        adc     tmp_x
        sta     MUL_C
        lda     #>L3_VRAM_OFFSET
        adc     #0
        sta     MUL_C+1
        stz     MUL_C+2
        sta     MUL_TO_DST
        lda     #$80
        sta     DST_ADDR+2

        ; Pack nibble based on lfsr_state[0]
        lda     lfsr_state
        and     #1
        bne     @odd_pixel
        lda     scratch_byte
        asl
        asl
        asl
        asl
        sta     DST_DATA
        jmp     @star_plotted
@odd_pixel:
        lda     scratch_byte
        sta     DST_DATA

@star_plotted:
        inc     tmp_y
        inc     tmp_y                   ; Step Y by 2 lines (~96 stars)
        lda     tmp_y
        cmp     #196
        bcc     @star_gen_loop

        rts

; 16-bit Galois LFSR pseudo-random generator
lfsr_next:
        lda     lfsr_state+1
        lsr
        lda     lfsr_state
        ror
        bcc     :+
        eor     #$B4
:       sta     lfsr_state
        lda     lfsr_state+1
        ror
        sta     lfsr_state+1
        rts

; ==============================================================================
; graphics_update_starfield - Twinkling Starfield Animation
; Modulates Palette 3 color entries ($DE02..$DE1F) in 60 Hz frame loop
; ==============================================================================
graphics_update_starfield:
        lda     #BANK_VCGA
        sta     BANK_SELECT_D

        inc     star_twinkle_timer
        lda     star_twinkle_timer
        and     #$01                    ; Advance every 2 frames for gentle twinkle
        bne     @skip_advance
        inc     star_twinkle_phase
@skip_advance:

        ; Modulate colors 1..15 in Palette 3
        ldx     #1                      ; Color index 1..15
@color_loop:
        phx
        dex
        lda     star_twinkle_phase
        clc
        adc     star_phase_table, x     ; Staggered phase
        and     #$0F                    ; 16 brightness levels
        asl                             ; Word index
        tay

        ; Select twinkle palette table by color group
        plx
        phx
        cpx     #4
        bcc     @use_white
        cpx     #7
        bcc     @use_cyan
        cpx     #10
        bcc     @use_yellow
        cpx     #13
        bcc     @use_red
@use_white:
        lda     star_twinkle_white, y
        sta     tmp1
        lda     star_twinkle_white+1, y
        sta     tmp1+1
        jmp     @write_palette
@use_cyan:
        lda     star_twinkle_cyan, y
        sta     tmp1
        lda     star_twinkle_cyan+1, y
        sta     tmp1+1
        jmp     @write_palette
@use_yellow:
        lda     star_twinkle_yellow, y
        sta     tmp1
        lda     star_twinkle_yellow+1, y
        sta     tmp1+1
        jmp     @write_palette
@use_red:
        lda     star_twinkle_red, y
        sta     tmp1
        lda     star_twinkle_red+1, y
        sta     tmp1+1

@write_palette:
        plx
        txa
        asl                             ; Offset in Palette 1 (entries 16..31): 32 + color * 2
        tay
        lda     tmp1
        sta     PALETTE_1 + 32, y
        lda     tmp1+1
        sta     PALETTE_1 + 33, y

        inx
        cpx     #16
        bne     @color_loop

        rts

; ==============================================================================
; blit_invader - Blit Invader Animation Frame to Layer 2 VRAM
; Uses VC83 Bus Accelerator Block Copy (COPY_SRC_DST, DST_FRAC, DST_MASK, MUL_TO_DST)
; to handle both byte-aligned (even X) and nibble-shifted (odd X) 4bpp blits.
; Inputs:
;   A = Invader index (0..54)
;   X = Frame (0 or 1, or 2..4 for explosion)
;   Y = Erase flag (0 = draw, 1 = erase)
; ==============================================================================
blit_invader:
        ; Save inputs
        sta     scratch_byte            ; Invader index (0..54)
        stx     tmp_x                   ; Frame (0..4)
        sty     tmp_y                   ; Erase flag (0 or 1)

        ; Reset Bus Accelerator pointers: 8bpp mode, steps = +1, fracs = 0, mask = $00
        stz     MODE

        ; 1. Lookup invader logical coordinates
        ldx     scratch_byte
        lda     invader_pos_x, x        ; Logical X low (0..319)
        sta     tmp1
        lda     invader_pos_x_hi, x     ; Logical X high (0..1)
        sta     tmp1+1
        lda     invader_pos_y, x        ; Logical Y (28..179)
        sta     tmp2

        ; 2. Compute relative Y within Layer 2 bitmap (VRAM base $2000)
        sec
        sbc     #L2_LOGICAL_Y           ; Relative Y (0..151)
        bcs     :+
        lda     #0
:       sta     MUL_A
        stz     MUL_A+1

        ; 3. Configure Multiply-Add: $2000 + (rel_Y * 160) + (logical_X >> 1)
        lda     #<L2_BYTE_STRIDE        ; 160 bytes per line
        sta     MUL_B
        stz     MUL_B+1
        lda     tmp1+1
        lsr                             ; Shift bit 8 into Carry
        lda     tmp1
        ror                             ; 2 pixels per byte in 4bpp (0..159)
        clc
        adc     #<L2_VRAM_OFFSET        ; $2000
        sta     MUL_C
        lda     #>L2_VRAM_OFFSET
        adc     #0
        sta     MUL_C+1
        stz     MUL_C+2
        lda     #$80                    ; Segment $80 (VRAM)
        sta     DST_ADDR+2

        ; 4. Determine Source bitmap pointer (12x8 @ 4bpp = 6 bytes/row x 8 rows)
        lda     tmp_y                   ; Erase flag
        bne     @use_blank
        lda     tmp_x                   ; Frame index
        cmp     #2                      ; Explosion frame (2, 3, or 4)?
        bcs     @use_explosion

        ; Standard Invader Frame: lookup type (0=Squid, 1=Crab, 2=Octopus)
        ldx     scratch_byte
        lda     invader_type_table, x   ; Type (0..2)
        asl                             ; type * 2
        clc
        adc     tmp_x                   ; (type * 2) + frame
        asl                             ; Word index in pointer table
        tax
        lda     invader_frame_ptrs, x
        sta     SRC_ADDR
        lda     invader_frame_ptrs+1, x
        sta     SRC_ADDR+1
        jmp     @src_ready

@use_explosion:
        ; tmp_x is 2, 3, or 4 -> index 6, 7, or 8 in invader_frame_ptrs
        clc
        adc     #4                      ; 2->6, 3->7, 4->8
        asl                             ; Word offset
        tax
        lda     invader_frame_ptrs, x
        sta     SRC_ADDR
        lda     invader_frame_ptrs+1, x
        sta     SRC_ADDR+1
        jmp     @src_ready

@use_blank:
        lda     #<invader_blank
        sta     SRC_ADDR
        lda     #>invader_blank
        sta     SRC_ADDR+1

@src_ready:
        stz     SRC_ADDR+2              ; Segment $00 (System RAM)

        ; 5. Configure sub-byte alignment d = (X & 1) * 4 and trailing mask ($FF >> d)
        ldx     #$FF                    ; Trailing 7th-byte mask for d = 0 ($FF = no-op write)
        lda     tmp1
        and     #1
        beq     @aligned_setup
        lda     #4                      ; d = 4 bits (1 pixel shift in 4bpp)
        ldx     #$0F                    ; Trailing 7th-byte mask for d = 4 ($0F = high nibble only)
@aligned_setup:
        sta     DST_FRAC                ; Sets d (0 or 4); MUL_TO_DST will auto-arm first-byte mask ($00 or $F0)

        ; 6. Unified Block-Copy Loop (works for any alignment s, d in 0..7)
        ldy     #8                      ; 8 scanlines
@row_loop:
        sta     MUL_TO_DST              ; DST_ADDR = row start, auto-arms DST_MASK ($00 or $F0)

        ; Priming read: loads S0 into src_latch (prev1)
        bit     COPY_SRC_DST

        ; Byte 0: first destination byte (merged under auto-armed first-byte mask)
        bit     DST_DATA                ; Latch first destination byte
        lda     COPY_SRC_DST            ; Read S1; outputs ({prev2, S0, S1} >> (8 + d - s))
        sta     COPY_SRC_DST            ; Write under first-byte mask (resets DST_MASK to $00)

        ; Bytes 1..5: 5 middle bytes (unmasked)
        lda     COPY_SRC_DST
        sta     COPY_SRC_DST
        lda     COPY_SRC_DST
        sta     COPY_SRC_DST
        lda     COPY_SRC_DST
        sta     COPY_SRC_DST
        lda     COPY_SRC_DST
        sta     COPY_SRC_DST
        lda     COPY_SRC_DST
        sta     COPY_SRC_DST

        ; Byte 6: trailing 7th byte (merged under X = $FF >> d; no-op when d = 0)
        bit     DST_DATA                ; Latch 7th destination byte
        lda     COPY_SRC_DST            ; Read S7; outputs ({S5, S6, S7} >> (8 + d - s))
        stx     DST_MASK                ; Arm trailing-byte mask ($FF when d=0, $0F when d=4)
        sta     COPY_SRC_DST            ; Write under trailing-byte mask

        ; SRC advanced N + 1 = 8 bytes for a 6-byte source row; step SRC_ADDR back by 2
        sec
        lda     SRC_ADDR
        sbc     #2
        sta     SRC_ADDR
        bcs     :+
        dec     SRC_ADDR+1
:
        inc     MUL_A                   ; Next scanline (rel_Y + 1)
        dey
        bne     @row_loop
        stz     DST_FRAC
        rts

; ==============================================================================
; graphics_clear_layer2 - Clear Layer 2 Playfield (24,320 Bytes to Zero)
; ==============================================================================
graphics_clear_layer2:
        set_dst_ptr L2_VRAM_OFFSET, $80
        lda     #1
        sta     DST_STEP
        stz     DST_STEP+1
        lda     #0
        ldx     #95                     ; 95 pages x 256 bytes = 24,320 bytes
        ldy     #0
@clear_loop:
        sta     DST_DATA_INC
        iny
        bne     @clear_loop
        dex
        bne     @clear_loop
        rts

; ==============================================================================
; update_player_sprite - Update Hardware Sprite Registers for Player Tank
; ==============================================================================
update_player_sprite:
        lda     #BANK_VCGA
        sta     BANK_SELECT_D

        lda     player_alive
        bne     @alive
        ; Tank destroyed: hide sprite
        lda     #STRETCH_2X
        sta     VCGA_SPRITE_BASE + (SPRITE_TANK_ROOT * SPRITE_STRIDE) + S_FLAGS
        rts
@alive:
        ; Transform player_x (0..319) to screen coordinate: ACTIVE_X + (player_x * 2)
        lda     player_x
        asl
        sta     tmp1
        lda     player_x+1
        rol
        sta     tmp1+1
        clc
        lda     tmp1
        adc     #<ACTIVE_X
        sta     VCGA_SPRITE_BASE + (SPRITE_TANK_ROOT * SPRITE_STRIDE) + S_X
        lda     tmp1+1
        adc     #>ACTIVE_X
        sta     VCGA_SPRITE_BASE + (SPRITE_TANK_ROOT * SPRITE_STRIDE) + S_X + 1

        ; Transform player_y to screen coordinate: 40 + (player_y * 2)
        lda     player_y
        asl
        sta     tmp1
        lda     player_y+1
        rol
        sta     tmp1+1
        clc
        lda     tmp1
        adc     #<ACTIVE_Y
        sta     VCGA_SPRITE_BASE + (SPRITE_TANK_ROOT * SPRITE_STRIDE) + S_Y
        lda     tmp1+1
        adc     #>ACTIVE_Y
        sta     VCGA_SPRITE_BASE + (SPRITE_TANK_ROOT * SPRITE_STRIDE) + S_Y + 1

        lda     #(SPRITE_ENABLE | SPRITE_Z_OVERRIDE | STRETCH_2X)
        sta     VCGA_SPRITE_BASE + (SPRITE_TANK_ROOT * SPRITE_STRIDE) + S_FLAGS
        rts

; ==============================================================================
; update_ufo_sprite - Update Hardware Sprite Registers for Mystery UFO
; ==============================================================================
update_ufo_sprite:
        lda     #BANK_VCGA
        sta     BANK_SELECT_D

        lda     ufo_active
        beq     @inactive
        ; Transform ufo_x (0..320) to screen coordinate: ACTIVE_X + (ufo_x * 2)
        lda     ufo_x
        asl
        sta     tmp1
        lda     ufo_x+1
        rol
        sta     tmp1+1
        clc
        lda     tmp1
        adc     #<ACTIVE_X
        sta     VCGA_SPRITE_BASE + (SPRITE_UFO_ROOT * SPRITE_STRIDE) + S_X
        lda     tmp1+1
        adc     #>ACTIVE_X
        sta     VCGA_SPRITE_BASE + (SPRITE_UFO_ROOT * SPRITE_STRIDE) + S_X + 1

        ; Transform ufo_y to screen coordinate: 40 + (ufo_y * 2)
        lda     ufo_y
        asl
        sta     tmp1
        lda     ufo_y+1
        rol
        sta     tmp1+1
        clc
        lda     tmp1
        adc     #<ACTIVE_Y
        sta     VCGA_SPRITE_BASE + (SPRITE_UFO_ROOT * SPRITE_STRIDE) + S_Y
        lda     tmp1+1
        adc     #>ACTIVE_Y
        sta     VCGA_SPRITE_BASE + (SPRITE_UFO_ROOT * SPRITE_STRIDE) + S_Y + 1

        lda     #(SPRITE_ENABLE | SPRITE_Z_OVERRIDE | STRETCH_2X)
        sta     VCGA_SPRITE_BASE + (SPRITE_UFO_ROOT * SPRITE_STRIDE) + S_FLAGS
        rts
@inactive:
        lda     #STRETCH_2X
        sta     VCGA_SPRITE_BASE + (SPRITE_UFO_ROOT * SPRITE_STRIDE) + S_FLAGS
        rts

; ==============================================================================
; update_missile_sprites - Update Hardware Sprites for Player & Alien Missiles
; ==============================================================================
update_missile_sprites:
        lda     #BANK_VCGA
        sta     BANK_SELECT_D

        ; 1. Player Missile (Sprite 8)
        lda     p_missile_active
        beq     @p_missile_off

        ; Transform p_missile_x to screen coordinate: (ACTIVE_X - 6) + (p_missile_x * 2)
        lda     p_missile_x
        asl
        sta     tmp1
        lda     p_missile_x+1
        rol
        sta     tmp1+1
        clc
        lda     tmp1
        adc     #<(ACTIVE_X - 6)
        sta     VCGA_SPRITE_BASE + (SPRITE_PLAYER_MISSILE * SPRITE_STRIDE) + S_X
        lda     tmp1+1
        adc     #>(ACTIVE_X - 6)
        sta     VCGA_SPRITE_BASE + (SPRITE_PLAYER_MISSILE * SPRITE_STRIDE) + S_X + 1

        ; Transform p_missile_y to screen coordinate: 40 + (p_missile_y * 2)
        lda     p_missile_y
        asl
        sta     tmp1
        lda     p_missile_y+1
        rol
        sta     tmp1+1
        clc
        lda     tmp1
        adc     #<ACTIVE_Y
        sta     VCGA_SPRITE_BASE + (SPRITE_PLAYER_MISSILE * SPRITE_STRIDE) + S_Y
        lda     tmp1+1
        adc     #>ACTIVE_Y
        sta     VCGA_SPRITE_BASE + (SPRITE_PLAYER_MISSILE * SPRITE_STRIDE) + S_Y + 1

        lda     #TILE_PLAYER_MISSILE
        sta     VCGA_SPRITE_BASE + (SPRITE_PLAYER_MISSILE * SPRITE_STRIDE) + S_TILE
        lda     #(ATTR_TRANSPARENT | (4 << 4) | (3 << 2) | ATTR_BPP_4)
        sta     VCGA_SPRITE_BASE + (SPRITE_PLAYER_MISSILE * SPRITE_STRIDE) + S_ATTR
        lda     #(SPRITE_ENABLE | SPRITE_Z_OVERRIDE | STRETCH_2X)
        sta     VCGA_SPRITE_BASE + (SPRITE_PLAYER_MISSILE * SPRITE_STRIDE) + S_FLAGS
        jmp     @inv_missiles
@p_missile_off:
        lda     #STRETCH_2X
        sta     VCGA_SPRITE_BASE + (SPRITE_PLAYER_MISSILE * SPRITE_STRIDE) + S_FLAGS

@inv_missiles:
        ; 2. Alien Missiles (Sprites 9, 10, 11)
        ldx     #0
@im_loop:
        phx
        lda     im_active, x
        bne     @im_active_slot
        ; Inactive: disable sprite
        plx
        lda     #STRETCH_2X
        ldy     im_sprite_table, x
        sta     VCGA_SPRITE_BASE + S_FLAGS, y
        jmp     @im_next

@im_active_slot:
        plx
        phx
        ldy     im_sprite_table, x
        txa
        asl                             ; Coordinate word index (x * 2)
        tax

        ; Transform im_x to screen coordinate: (ACTIVE_X - 6) + (im_x * 2)
        lda     im_x, x
        asl
        sta     tmp1
        lda     im_x+1, x
        rol
        sta     tmp1+1
        clc
        lda     tmp1
        adc     #<(ACTIVE_X - 6)
        sta     VCGA_SPRITE_BASE + S_X, y
        lda     tmp1+1
        adc     #>(ACTIVE_X - 6)
        sta     VCGA_SPRITE_BASE + S_X + 1, y

        ; Transform im_y to screen coordinate: 40 + (im_y * 2)
        lda     im_y, x
        asl
        sta     tmp1
        lda     im_y+1, x
        rol
        sta     tmp1+1
        clc
        lda     tmp1
        adc     #<ACTIVE_Y
        sta     VCGA_SPRITE_BASE + S_Y, y
        lda     tmp1+1
        adc     #>ACTIVE_Y
        sta     VCGA_SPRITE_BASE + S_Y + 1, y

        plx
        phx
        ; Tile index = TILE_INV_MISSILE_BASE + (im_type * 3) + im_anim_frame
        lda     im_type, x
        sta     tmp1
        asl
        clc
        adc     tmp1                    ; im_type * 3
        clc
        adc     im_anim_frame, x
        clc
        adc     #TILE_INV_MISSILE_BASE
        ldy     im_sprite_table, x
        sta     VCGA_SPRITE_BASE + S_TILE, y
        lda     #(ATTR_TRANSPARENT | (4 << 4) | (3 << 2) | ATTR_BPP_4)
        sta     VCGA_SPRITE_BASE + S_ATTR, y
        lda     #(SPRITE_ENABLE | SPRITE_Z_OVERRIDE | STRETCH_2X)
        sta     VCGA_SPRITE_BASE + S_FLAGS, y
        plx

@im_next:
        inx
        cpx     #3
        bne     @im_loop

        rts

; ==============================================================================
; update_explosion_sprites - Update Hardware Sprites for 4-Sprite Explosion Burst
; ==============================================================================
update_explosion_sprites:
        lda     #BANK_VCGA
        sta     BANK_SELECT_D

        ldx     #0
@exp_loop:
        ldy     exp_sprite_table, x
        lda     exp_active
        beq     @exp_slot_off
        lda     exp_frame, x
        bmi     @exp_slot_off

        ; Transform exp_x to screen coordinate: ACTIVE_X + (exp_x * 2)
        lda     exp_x_lo, x
        asl
        sta     tmp1
        lda     exp_x_hi, x
        rol
        sta     tmp1+1
        clc
        lda     tmp1
        adc     #<ACTIVE_X
        sta     VCGA_SPRITE_BASE + S_X, y
        lda     tmp1+1
        adc     #>ACTIVE_X
        sta     VCGA_SPRITE_BASE + S_X + 1, y

        ; Transform exp_y to screen coordinate: ACTIVE_Y + (exp_y * 2)
        lda     exp_y_lo, x
        asl
        sta     tmp1
        lda     exp_y_hi, x
        rol
        sta     tmp1+1
        clc
        lda     tmp1
        adc     #<ACTIVE_Y
        sta     VCGA_SPRITE_BASE + S_Y, y
        lda     tmp1+1
        adc     #>ACTIVE_Y
        sta     VCGA_SPRITE_BASE + S_Y + 1, y

        ; Select 4 quadrant tiles: base + (exp_frame * 4) + 0..3
        lda     exp_frame, x
        asl
        asl
        sta     tmp1
        lda     exp_active
        cmp     #2
        beq     @tank_tiles
        lda     #TILE_EXP_UFO_BASE
        bra     @set_tiles
@tank_tiles:
        lda     #TILE_EXP_TANK_BASE
@set_tiles:
        clc
        adc     tmp1
        sta     VCGA_SPRITE_BASE + (0 * SPRITE_STRIDE) + S_TILE, y
        inc     A
        sta     VCGA_SPRITE_BASE + (1 * SPRITE_STRIDE) + S_TILE, y
        inc     A
        sta     VCGA_SPRITE_BASE + (2 * SPRITE_STRIDE) + S_TILE, y
        inc     A
        sta     VCGA_SPRITE_BASE + (3 * SPRITE_STRIDE) + S_TILE, y

        lda     #(ATTR_TRANSPARENT | (4 << 4) | (3 << 2) | ATTR_BPP_4)
        sta     VCGA_SPRITE_BASE + S_ATTR, y
        lda     #(SPRITE_ENABLE | SPRITE_Z_OVERRIDE | STRETCH_2X)
        sta     VCGA_SPRITE_BASE + S_FLAGS, y
        bra     @exp_next

@exp_slot_off:
        lda     #STRETCH_2X
        sta     VCGA_SPRITE_BASE + S_FLAGS, y

@exp_next:
        inx
        cpx     #4
        bne     @exp_loop
        rts

; ==============================================================================
; graphics_hide_gameplay - Hide Layers 1 & 2 and Gameplay Sprites for UI Screens
; ==============================================================================
graphics_hide_gameplay:
        lda     #BANK_VCGA
        sta     BANK_SELECT_D

        stz     VCGA_L1_BASE + L_MODE
        stz     VCGA_L2_BASE + L_MODE

        lda     #STRETCH_2X
        sta     VCGA_SPRITE_BASE + (SPRITE_TANK_ROOT * SPRITE_STRIDE) + S_FLAGS
        sta     VCGA_SPRITE_BASE + (SPRITE_UFO_ROOT * SPRITE_STRIDE) + S_FLAGS
        sta     VCGA_SPRITE_BASE + (SPRITE_PLAYER_MISSILE * SPRITE_STRIDE) + S_FLAGS
        sta     VCGA_SPRITE_BASE + (SPRITE_INV_MISSILE0 * SPRITE_STRIDE) + S_FLAGS
        sta     VCGA_SPRITE_BASE + (SPRITE_INV_MISSILE1 * SPRITE_STRIDE) + S_FLAGS
        sta     VCGA_SPRITE_BASE + (SPRITE_INV_MISSILE2 * SPRITE_STRIDE) + S_FLAGS
        sta     VCGA_SPRITE_BASE + (SPRITE_EXP0_ROOT * SPRITE_STRIDE) + S_FLAGS
        sta     VCGA_SPRITE_BASE + (SPRITE_EXP1_ROOT * SPRITE_STRIDE) + S_FLAGS
        sta     VCGA_SPRITE_BASE + (SPRITE_EXP2_ROOT * SPRITE_STRIDE) + S_FLAGS
        sta     VCGA_SPRITE_BASE + (SPRITE_EXP3_ROOT * SPRITE_STRIDE) + S_FLAGS
        rts

; ==============================================================================
; graphics_show_gameplay - Enable Layers 1 & 2 for Active Gameplay
; ==============================================================================
graphics_show_gameplay:
        lda     #BANK_VCGA
        sta     BANK_SELECT_D

        lda     #LAYER_MODE_BITMAP
        sta     VCGA_L1_BASE + L_MODE
        sta     VCGA_L2_BASE + L_MODE
        rts

