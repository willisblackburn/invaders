; ==============================================================================
; ac6502/graphics.s - PICOVDP Display, Hardware Sprites, Starfield, & Shields
; ==============================================================================

.export graphics_init, graphics_update_starfield, blit_invader
.export graphics_clear_layer2, update_player_sprite, update_ufo_sprite, update_missile_sprites
.export update_explosion_sprites
.export draw_string_l0, draw_string_l0_fg, draw_char_l0, clear_l0_rows
.export graphics_hide_gameplay, graphics_show_gameplay
.export hal_select_shields, hal_sync_shields, hal_sync_shield_crater

.segment "RODATA"

; Layer 1 column offsets for the 4 bunkers (logical X = 40, 112, 184, 256 -> cols 5, 14, 23, 32)
bunker_tile_cols:
        .byte   5, 14, 23, 32

; Byte column offsets within a 80-byte shield buffer row for each bunker (10, 28, 46, 64)
bunker_buf_cols:
        .byte   10, 28, 46, 64

; Modulo-3 lookup for 2-bit missile animation frame (0->0, 1->1, 2->2, 3->1)
im_frame_mod3:
        .byte   0, 1, 2, 1

.segment "CODE"

; ==============================================================================
; PICOVDP Low-Level Access Helpers
; ==============================================================================

; Write VDP register: A = value, X = register number ($00..$30)
vdp_set_reg:
        sta     VC_REG
        txa
        ora     #$80
        sta     VC_REG
        rts

; Set 16-bit VRAM write address across full 64 KB VRAM:
; Inputs: A = address low (A7:A0), X = address high (A15:A8)
; Preserves: Y
vdp_set_write:
        pha                             ; Save A7:A0
        txa
        rol                             ; b7 -> C
        rol                             ; b6 -> C, b7 -> b0
        rol                             ; b6 -> b0, b7 -> b1
        and     #$03                    ; Bank 0..3 (A15:A14)
        sta     VC_REG
        lda     #(VDP_REG_VBANK | $80)
        sta     VC_REG
        pla                             ; Restore A7:A0
        sta     VC_REG
        txa
        and     #$3F                    ; Intra-bank high byte (A13:A8)
        ora     #$40                    ; Write command bit
        sta     VC_REG
        rts

; Compute Layer 1 Name Table address ($1000 + (row + 2) * 40 + col) into A (lo), X (hi)
; Inputs: A = col (0..39), X = logical row (0..24)
; Clobbers: tmp_x, tmp_y
l1_name_addr:
        sta     tmp_x                   ; Save col
        txa
        cpx     #24
        bcc     :+
        inc     A                       ; Place bottom status bar (row 24) 1 row lower (screen row 27)
:       clc
        adc     #AC_ROW_OFFSET          ; Screen row = logical row + 2 (or +3 for row 24)
        sta     tmp_y
        ; (row * 40) = (row * 8) + (row * 32)
        asl
        asl
        asl                             ; row * 8 (fits in 8 bits for row <= 29: 29*8 = 232)
        sta     scratch_byte
        stz     tmp_y                   ; Use tmp_y as high byte accumulator
        asl                             ; row * 16
        rol     tmp_y
        asl                             ; row * 32
        rol     tmp_y
        clc
        adc     scratch_byte            ; + row * 8 = row * 40
        bcc     :+
        inc     tmp_y
:
        clc
        adc     tmp_x                   ; + col
        bcc     :+
        inc     tmp_y
:
        pha
        lda     tmp_y
        clc
        adc     #>VRAM_L1_NAME          ; + $1000
        tax
        pla
        rts

; ==============================================================================
; graphics_init - Initialize PICOVDP Full Mode (320x240), Palettes, Tiles, & Sprites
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

        ; Sync command flip-flop by reading status register once
        lda     VC_STATUS

        ; 1. Configure PICOVDP Core & Mode Registers
        lda     #$01
        ldx     #VDP_REG_VINC           ; Auto-increment +1
        jsr     vdp_set_reg

        lda     #$00
        ldx     #VDP_REG_STATSEL_A      ; Port A reads STAT0
        jsr     vdp_set_reg

        lda     #$00
        ldx     #VDP_REG_IRQEN          ; VDP IRQs disabled (polled VBlank)
        jsr     vdp_set_reg

        lda     #$3F
        ldx     #VDP_REG_PALBASE        ; Palette at $FC00
        jsr     vdp_set_reg

        lda     #$04
        ldx     #VDP_REG_VMODE          ; Full mode: 320x240 (40x30 cells of 8x8)
        jsr     vdp_set_reg

        lda     #$00
        ldx     #VDP_REG_COLOR          ; Backdrop = color 0 of L0PAL
        jsr     vdp_set_reg

        ; 2. Configure Layer 0: Twinkling Starfield (4bpp, no attr table, L0PAL=1)
        lda     #$00
        ldx     #VDP_REG_L0NAME         ; $0000
        jsr     vdp_set_reg
        lda     #$00
        ldx     #VDP_REG_L0ATTR
        jsr     vdp_set_reg
        lda     #$08
        ldx     #VDP_REG_L0PAT          ; $4000
        jsr     vdp_set_reg
        lda     #$00
        ldx     #VDP_REG_L0SCRX
        jsr     vdp_set_reg
        lda     #$00
        ldx     #VDP_REG_L0SCRY
        jsr     vdp_set_reg
        lda     #$3E                    ; 4bpp (10), attr None (11), enabled (1), idx0 opaque (1)
        ldx     #VDP_REG_L0CTRL
        jsr     vdp_set_reg
        lda     #$01                    ; Sub-palette 1 ($FC20)
        ldx     #VDP_REG_L0PAL
        jsr     vdp_set_reg

        ; 3. Configure Layer 1: HUD Text & Bunker Shields (4bpp, per-cell attr)
        lda     #$04
        ldx     #VDP_REG_L1NAME         ; $1000
        jsr     vdp_set_reg
        lda     #$06
        ldx     #VDP_REG_L1ATTR         ; $1800
        jsr     vdp_set_reg
        lda     #$10
        ldx     #VDP_REG_L1PAT          ; $8000
        jsr     vdp_set_reg
        lda     #$00
        ldx     #VDP_REG_L1SCRX
        jsr     vdp_set_reg
        lda     #$00
        ldx     #VDP_REG_L1SCRY
        jsr     vdp_set_reg
        lda     #$12                    ; 4bpp (10), per-cell attr (00), enabled (1), idx0 transparent (0)
        ldx     #VDP_REG_L1CTRL
        jsr     vdp_set_reg
        lda     #$00
        ldx     #VDP_REG_L1PAL
        jsr     vdp_set_reg

        ; 4. Configure Hardware Sprites: 64 slots, 16x16 @ 4bpp, 32 per scanline
        lda     #$40
        ldx     #VDP_REG_SPRATTR        ; $2000
        jsr     vdp_set_reg
        lda     #$18
        ldx     #VDP_REG_SPRPAT         ; $C000
        jsr     vdp_set_reg
        lda     #64                     ; 64 active sprites (Tank, UFO, 4 Missiles, 55 Invaders, 3 Burst)
        ldx     #VDP_REG_SPRCOUNT
        jsr     vdp_set_reg
        lda     #$21                    ; 4bpp (10), $D0 terminator off (0), sprites enabled (1)
        ldx     #VDP_REG_SPRCTRL
        jsr     vdp_set_reg
        lda     #32                     ; Up to 32 sprites per scanline
        ldx     #VDP_REG_SPRLIMIT
        jsr     vdp_set_reg
        lda     #$00
        ldx     #VDP_REG_SPRPAL
        jsr     vdp_set_reg

        ; 5. Upload 5 Sub-Palettes (160 bytes) to $FC00
        lda     #<VRAM_PALETTE
        ldx     #>VRAM_PALETTE
        jsr     vdp_set_write
        ldx     #0
@pal_loop:
        lda     ac6502_palettes_data, x
        sta     VC_DATA
        inx
        cpx     #160
        bne     @pal_loop

        ; 6. Clear Layer 1 Pattern Table ($8000..$93FF = 20 pages) and upload Font Tiles 16..95 ($8200)
        lda     #<VRAM_L1_PAT
        ldx     #>VRAM_L1_PAT
        jsr     vdp_set_write
        ldx     #20
        ldy     #0
        lda     #0
@clr_l1pat:
        sta     VC_DATA
        iny
        bne     @clr_l1pat
        dex
        bne     @clr_l1pat

        lda     #<(VRAM_L1_PAT + (16 * 32))
        ldx     #>(VRAM_L1_PAT + (16 * 32))
        jsr     vdp_set_write
        lda     #<ac6502_font_tiles
        sta     ptr1
        lda     #>ac6502_font_tiles
        sta     ptr1+1
        ldx     #10                     ; 10 pages x 256 bytes = 2560 bytes (80 tiles)
        ldy     #0
@font_loop:
        lda     (ptr1), y
        sta     VC_DATA
        iny
        bne     @font_loop
        inc     ptr1+1
        dex
        bne     @font_loop

        ; 7. Clear Layer 1 Name Table ($1000, 1200B) to Space ($20) & Attr Table ($1800, 1200B) to $00
        lda     #<VRAM_L1_NAME
        ldx     #>VRAM_L1_NAME
        jsr     vdp_set_write
        ldx     #5                      ; 5 pages = 1280 bytes
        ldy     #0
        lda     #TILE_SPACE
@clr_l1name:
        sta     VC_DATA
        iny
        bne     @clr_l1name
        dex
        bne     @clr_l1name

        lda     #<VRAM_L1_ATTR
        ldx     #>VRAM_L1_ATTR
        jsr     vdp_set_write
        ldx     #5                      ; 5 pages = 1280 bytes
        ldy     #0
        lda     #$00                    ; Sub-palette 0 (HUD & Font)
@clr_l1attr:
        sta     VC_DATA
        iny
        bne     @clr_l1attr
        dex
        bne     @clr_l1attr

        ; 8. Upload Sprite Pattern Table ($C000)
        jsr     ac_init_sprite_patterns

        ; 9. Park all 64 Hardware Sprites at Y = 240 ($F0)
        lda     #<VRAM_SPR_ATTR
        ldx     #>VRAM_SPR_ATTR
        jsr     vdp_set_write
        ldx     #0
        lda     #$F0
@park_all:
        sta     VC_DATA
        stz     VC_DATA
        stz     VC_DATA
        stz     VC_DATA
        inx
        cpx     #64
        bne     @park_all

        ; 10. Generate Procedural Starfield on Layer 0
        jsr     generate_procedural_starfield

        ; 11. Enable Display and 16x16 Sprites in MODE1 ($01 = $42)
        lda     #$00
        ldx     #VDP_REG_MODE0
        jsr     vdp_set_reg
        lda     #$42                    ; DISP=1, SPRSIZE=1 (16x16)
        ldx     #VDP_REG_MODE1
        jsr     vdp_set_reg

        ; 12. Render Initial HUD Text on Layer 1
        jsr     hud_redraw_gameplay
        rts

; ==============================================================================
; ac_init_sprite_patterns - Populate $C000 Sprite Pattern Table
; ==============================================================================
ac_init_sprite_patterns:
        ; 1. Clear $C000..$CEFF (120 patterns = 3840 bytes = 15 pages) to $00
        lda     #<VRAM_SPR_PAT
        ldx     #>VRAM_SPR_PAT
        jsr     vdp_set_write
        ldx     #15
        ldy     #0
        lda     #0
@clr_sprpat:
        sta     VC_DATA
        iny
        bne     @clr_sprpat
        dex
        bne     @clr_sprpat

        ; 2. Upload 9 Invader/Explosion frames (each has 32B TL + 32B TR; BL & BR stay 0)
        lda     #<ac6502_invader_sprites
        sta     ptr1
        lda     #>ac6502_invader_sprites
        sta     ptr1+1
        lda     #<VRAM_SPR_PAT
        sta     ptr2
        lda     #>VRAM_SPR_PAT
        sta     ptr2+1

        ldx     #9                      ; 9 frames
@inv_pat_loop:
        phx
        ; Write TL (32 bytes) to ptr2 ($C000 + f * 128)
        lda     ptr2
        ldx     ptr2+1
        jsr     vdp_set_write
        ldy     #0
@tl_loop:
        lda     (ptr1), y
        sta     VC_DATA
        iny
        cpy     #32
        bne     @tl_loop

        ; Write TR (32 bytes) to ptr2 + 64 ($C000 + f * 128 + 64)
        lda     ptr2
        clc
        adc     #64
        ldx     ptr2+1
        bcc     :+
        inx
:       jsr     vdp_set_write
        ldy     #32
@tr_loop:
        lda     (ptr1), y
        sta     VC_DATA
        iny
        cpy     #64
        bne     @tr_loop

        ; Advance ptr1 by 64 and ptr2 by 128
        lda     ptr1
        clc
        adc     #64
        sta     ptr1
        bcc     :+
        inc     ptr1+1
:
        lda     ptr2
        clc
        adc     #128
        sta     ptr2
        bcc     :+
        inc     ptr2+1
:
        plx
        dex
        bne     @inv_pat_loop

        ; 3. Upload Tank (Pattern 36, $C480, 128B) and UFO (Pattern 40, $C500, 128B)
        lda     #<(VRAM_SPR_PAT + (AC_PAT_TANK * 32))
        ldx     #>(VRAM_SPR_PAT + (AC_PAT_TANK * 32))
        jsr     vdp_set_write
        ldx     #0
@tank_ufo_loop:
        lda     ac6502_tank_ufo_sprites, x
        sta     VC_DATA
        inx
        bne     @tank_ufo_loop          ; 256 bytes total

        ; 4. Upload 10 Missile frames (Patterns 44, 48, .., 80 at $C580 + m * 128, 32B TL each)
        lda     #<ac6502_missile_sprites
        sta     ptr1
        lda     #>ac6502_missile_sprites
        sta     ptr1+1
        lda     #<(VRAM_SPR_PAT + (AC_PAT_PMISSILE * 32))
        sta     ptr2
        lda     #>(VRAM_SPR_PAT + (AC_PAT_PMISSILE * 32))
        sta     ptr2+1

        ldx     #10                     ; 10 missile frames
@msl_pat_loop:
        phx
        lda     ptr2
        ldx     ptr2+1
        jsr     vdp_set_write
        ldy     #0
@msl_tl:
        lda     (ptr1), y
        sta     VC_DATA
        iny
        cpy     #32
        bne     @msl_tl

        ; Advance ptr1 by 32 and ptr2 by 128
        lda     ptr1
        clc
        adc     #32
        sta     ptr1
        bcc     :+
        inc     ptr1+1
:
        lda     ptr2
        clc
        adc     #128
        sta     ptr2
        bcc     :+
        inc     ptr2+1
:
        plx
        dex
        bne     @msl_pat_loop

        ; 5. Upload 8 UFO & Tank Explosion 16x16 frames (Patterns 84..112 at $CA80, 1024B = 4 pages)
        lda     #<(VRAM_SPR_PAT + (AC_PAT_EXP_UFO_BASE * 32))
        ldx     #>(VRAM_SPR_PAT + (AC_PAT_EXP_UFO_BASE * 32))
        jsr     vdp_set_write
        lda     #<ac6502_explosion_sprites
        sta     ptr1
        lda     #>ac6502_explosion_sprites
        sta     ptr1+1
        ldx     #4                      ; 4 pages x 256 bytes = 1024 bytes
        ldy     #0
@exp_pat_loop:
        lda     (ptr1), y
        sta     VC_DATA
        iny
        bne     @exp_pat_loop
        inc     ptr1+1
        dex
        bne     @exp_pat_loop
        rts

; ==============================================================================
; generate_procedural_starfield - Populate Layer 0 Star Tiles & Name Table
; ==============================================================================
generate_procedural_starfield:
        ; 1. Clear Layer 0 Pattern Table ($4000..$4BFF = 96 tiles = 12 pages) to $00
        lda     #<VRAM_L0_PAT
        ldx     #>VRAM_L0_PAT
        jsr     vdp_set_write
        ldx     #12
        ldy     #0
        lda     #0
@clr_l0pat:
        sta     VC_DATA
        iny
        bne     @clr_l0pat
        dex
        bne     @clr_l0pat

        ; 2. Create 64 distinct single-star 8x8 tiles (tiles 1..64) at $4020..$481F
        lda     #1
        sta     loop_cnt                ; Tile index 1..64
@gen_star_tile:
        jsr     lfsr_next
        ; Compute tile base address = $4000 + loop_cnt * 32 + (lfsr_lo & $1F)
        lda     loop_cnt
        sta     tmp1
        stz     tmp1+1
        asl     tmp1
        rol     tmp1+1
        asl     tmp1
        rol     tmp1+1
        asl     tmp1
        rol     tmp1+1
        asl     tmp1
        rol     tmp1+1
        asl     tmp1
        rol     tmp1+1                  ; tmp1 = loop_cnt * 32

        lda     lfsr_state
        and     #$1F                    ; Byte offset 0..31 within 8x8 tile
        clc
        adc     tmp1
        sta     tmp1
        lda     tmp1+1
        adc     #>VRAM_L0_PAT
        tax
        lda     tmp1
        jsr     vdp_set_write

        ; Star color = (lfsr_hi & $0E) + 1 (1..15)
        lda     lfsr_state+1
        and     #$0E
        inc     A
        bit     lfsr_state
        bvs     :+
        asl
        asl
        asl
        asl
:       sta     VC_DATA

        inc     loop_cnt
        lda     loop_cnt
        cmp     #65
        bcc     @gen_star_tile

        ; 3. Clear Layer 0 Name Table ($0000..$04AF) and scatter star tiles 1..64
        lda     #<VRAM_L0_NAME
        ldx     #>VRAM_L0_NAME
        jsr     vdp_set_write
        ldx     #0
        stx     loop_cnt
@fill_l0_rows:
        ldy     #40
@fill_l0_cols:
        jsr     lfsr_next
        ; Place a star in ~1 out of 8 cells
        lda     lfsr_state
        and     #$07
        bne     @empty_space
        lda     lfsr_state+1
        and     #$3F
        inc     A                       ; Tile 1..64
        bra     @write_l0_cell
@empty_space:
        lda     #0                      ; Tile 0 = empty black space
@write_l0_cell:
        sta     VC_DATA
        dey
        bne     @fill_l0_cols
        inc     loop_cnt
        lda     loop_cnt
        cmp     #30                     ; 30 rows x 40 cols = 1200 cells
        bcc     @fill_l0_rows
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
; graphics_update_starfield - Modulate Sub-Palette 1 ($FC22..$FC3F) at 60 Hz
; ==============================================================================
graphics_update_starfield:
        inc     star_twinkle_timer
        lda     star_twinkle_timer
        and     #$01
        bne     @skip_advance
        inc     star_twinkle_phase
@skip_advance:
        ; Point VDP at Sub-palette 1 Color 1 ($FC22) for streaming 15 colors (30 bytes)
        lda     #<(VRAM_PALETTE + $22)
        ldx     #>(VRAM_PALETTE + $22)
        jsr     vdp_set_write

        ldx     #1                      ; Color index 1..15
@color_loop:
        phx
        dex
        lda     star_twinkle_phase
        clc
        adc     star_phase_table, x
        and     #$0F
        asl
        tay

        plx
        cpx     #4
        bcc     @use_white
        cpx     #7
        bcc     @use_cyan
        cpx     #10
        bcc     @use_yellow
        cpx     #13
        bcc     @use_red
@use_white:
        lda     star_twinkle_white_pico, y
        sta     VC_DATA
        lda     star_twinkle_white_pico+1, y
        sta     VC_DATA
        bra     @next_color
@use_cyan:
        lda     star_twinkle_cyan_pico, y
        sta     VC_DATA
        lda     star_twinkle_cyan_pico+1, y
        sta     VC_DATA
        bra     @next_color
@use_yellow:
        lda     star_twinkle_yellow_pico, y
        sta     VC_DATA
        lda     star_twinkle_yellow_pico+1, y
        sta     VC_DATA
        bra     @next_color
@use_red:
        lda     star_twinkle_red_pico, y
        sta     VC_DATA
        lda     star_twinkle_red_pico+1, y
        sta     VC_DATA
@next_color:
        inx
        cpx     #16
        bne     @color_loop
        rts

; ==============================================================================
; HUD & Text Rendering on Layer 1 ($1000)
; ==============================================================================

; draw_string_l0: A = Column (0..39), X = Logical Row (0..24), ptr1 = String Address
draw_string_l0:
        jsr     l1_name_addr
        jsr     vdp_set_write
        ldy     #0
@str_loop:
        lda     (ptr1), y
        beq     @str_done
        sta     VC_DATA
        iny
        bne     @str_loop
@str_done:
        rts

; draw_string_l0_fg: A = Column (0..39), X = Logical Row (0..24), ptr1 = String Address
; Sets Priority=1 ($40) in Layer 1 Attribute Table so text renders in front of sprites.
draw_string_l0_fg:
        jsr     l1_name_addr
        pha                             ; Save Name Table lo
        phx                             ; Save Name Table hi
        jsr     vdp_set_write
        ldy     #0
@fg_str_loop:
        lda     (ptr1), y
        beq     @fg_str_done
        sta     VC_DATA
        iny
        bne     @fg_str_loop
@fg_str_done:
        plx                             ; Restore Name Table hi
        txa
        clc
        adc     #$08                    ; Attribute Table hi ($1800 = $1000 + $0800)
        tax
        pla                             ; Restore Name Table lo
        cpy     #0
        beq     @fg_attr_done
        jsr     vdp_set_write
        lda     #$40                    ; Priority=1 ($40) | Sub-palette 0
@fg_attr_loop:
        sta     VC_DATA
        dey
        bne     @fg_attr_loop
@fg_attr_done:
        rts

; draw_char_l0: A = Character/Tile, X = Column (0..39), Y = Logical Row (0..24)
draw_char_l0:
        pha                             ; Save char
        stx     tmp_x                   ; Save column
        tya
        tax                             ; X = logical row
        lda     tmp_x                   ; A = column
        jsr     l1_name_addr
        jsr     vdp_set_write
        pla
        sta     VC_DATA
        rts

; clear_l0_rows: Clear Layer 1 rows A to X (inclusive) with TILE_SPACE ($20)
; and reset their Layer 1 Attribute Table entries ($1800) to $00.
clear_l0_rows:
        sta     tmp1                    ; Start row
        txa
        sec
        sbc     tmp1
        inc     A
        sta     tmp1+1                  ; Row count = end_row - start_row + 1

        ldx     tmp1                    ; X = start row
        lda     #0                      ; A = col 0
        jsr     l1_name_addr
        pha                             ; Save Name Table lo
        phx                             ; Save Name Table hi
        jsr     vdp_set_write

        ldx     tmp1+1                  ; Number of 40-column rows to clear
        lda     #TILE_SPACE
@row_clr:
        ldy     #40
@col_clr:
        sta     VC_DATA
        dey
        bne     @col_clr
        dex
        bne     @row_clr

        plx                             ; Restore Name Table hi
        txa
        clc
        adc     #$08                    ; Attribute Table hi ($1800 = $1000 + $0800)
        tax
        pla                             ; Restore Name Table lo
        jsr     vdp_set_write

        ldx     tmp1+1
        lda     #$00
@attr_row_clr:
        ldy     #40
@attr_col_clr:
        sta     VC_DATA
        dey
        bne     @attr_col_clr
        dex
        bne     @attr_row_clr
        rts

; ==============================================================================
; Hardware Sprite Routines (Slots 0..60 in VRAM_SPR_ATTR $2000)
; ==============================================================================

; blit_invader - Update Hardware Sprite Slot (6 + A) for Invader A (0..54)
; Inputs:
;   A = Invader index (0..54)
;   X = Frame (0 or 1, or 2..4 for explosion)
;   Y = Erase flag (0 = draw, 1 = erase)
blit_invader:
        sta     scratch_byte            ; Invader index (0..54)
        stx     tmp_x                   ; Frame (0..4)
        sty     tmp_y                   ; Erase flag (0 or 1)

        ; If erase_flag == 1 and invader is still alive, skip redundant pre-move erase
        cpy     #0
        beq     @do_update
        ldx     scratch_byte
        lda     invader_alive_grid, x
        beq     @erase_dead
        rts

@erase_dead:
        ; Point VDP at Sprite Slot (6 + idx) * 4 = $2018 + idx * 4
        lda     scratch_byte
        asl
        asl                             ; idx * 4 (0..216)
        clc
        adc     #<(VRAM_SPR_ATTR + (AC_SPR_INVADER_BASE * 4))
        ldx     #>(VRAM_SPR_ATTR + (AC_SPR_INVADER_BASE * 4))
        bcc     :+
        inx
:       jsr     vdp_set_write
        lda     #$F0                    ; Y = 240 (offscreen)
        sta     VC_DATA
        rts

@do_update:
        ; 1. Determine pattern number (4 patterns per 16x16 sprite)
        lda     tmp_x
        cmp     #2
        bcs     @exp_pat
        ldx     scratch_byte
        lda     invader_type_table, x   ; 0=Squid, 1=Crab, 2=Octo
        asl                             ; type * 2
        clc
        adc     tmp_x                   ; + frame (0..5)
        bra     @shift_pat
@exp_pat:
        clc
        adc     #4                      ; 2->6, 3->7, 4->8
@shift_pat:
        asl
        asl                             ; pattern = frame_idx * 4 (0, 4, .., 32)
        sta     tmp_y                   ; Save pattern index

        ; 2. Set VDP write address to $2018 + idx * 4
        lda     scratch_byte
        asl
        asl
        clc
        adc     #<(VRAM_SPR_ATTR + (AC_SPR_INVADER_BASE * 4))
        ldx     #>(VRAM_SPR_ATTR + (AC_SPR_INVADER_BASE * 4))
        bcc     :+
        inx
:       jsr     vdp_set_write

        ; 3. Write Y (+16), X (low), Pattern, Attr (Sub-palette 2 | Pri 1 | X bit 8)
        ldx     scratch_byte
        lda     invader_pos_y, x
        clc
        adc     #AC_Y_OFFSET_PX
        sta     VC_DATA                 ; +0: Y

        lda     invader_pos_x, x
        sta     VC_DATA                 ; +1: X low

        lda     tmp_y
        sta     VC_DATA                 ; +2: Pattern

        lda     invader_pos_x_hi, x
        lsr                             ; Bit 0 (X bit 8) -> Carry
        lda     #$42                    ; Priority=1 ($40) | Sub-palette 2 ($02)
        bcc     :+
        ora     #$80                    ; Set X bit 8
:       sta     VC_DATA                 ; +3: Attr
        rts

; graphics_clear_layer2 - Park all 55 Invader Hardware Sprites (Slots 6..60)
graphics_clear_layer2:
        lda     #<(VRAM_SPR_ATTR + (AC_SPR_INVADER_BASE * 4))
        ldx     #>(VRAM_SPR_ATTR + (AC_SPR_INVADER_BASE * 4))
        jsr     vdp_set_write
        ldx     #55
        lda     #$F0
@clr_inv_spr:
        sta     VC_DATA
        stz     VC_DATA
        stz     VC_DATA
        stz     VC_DATA
        dex
        bne     @clr_inv_spr
        rts

; update_player_sprite - Update Slot 0 ($2000) for Player Tank
update_player_sprite:
        lda     player_alive
        bne     @alive
        ; Preserve Slot 0 while Tank explosion particle 3 is active in it
        lda     exp_active
        cmp     #2
        bne     @park_tank
        lda     exp_frame + 3
        bpl     @tank_done
@park_tank:
        lda     #<(VRAM_SPR_ATTR + (AC_SPR_TANK * 4))
        ldx     #>(VRAM_SPR_ATTR + (AC_SPR_TANK * 4))
        jsr     vdp_set_write
        lda     #$F0
        sta     VC_DATA
@tank_done:
        rts
@alive:
        lda     #<(VRAM_SPR_ATTR + (AC_SPR_TANK * 4))
        ldx     #>(VRAM_SPR_ATTR + (AC_SPR_TANK * 4))
        jsr     vdp_set_write

        lda     player_y
        clc
        adc     #AC_Y_OFFSET_PX
        sta     VC_DATA                 ; +0: Y

        lda     player_x
        sta     VC_DATA                 ; +1: X low

        lda     #AC_PAT_TANK
        sta     VC_DATA                 ; +2: Pattern 36

        lda     player_x+1
        lsr
        lda     #$43                    ; Priority=1 ($40) | Sub-palette 3 ($03)
        bcc     :+
        ora     #$80
:       sta     VC_DATA                 ; +3: Attr
        rts

; update_ufo_sprite - Update Slot 1 ($2004) for Mystery UFO
update_ufo_sprite:
        lda     ufo_active
        bne     @active
        ; Preserve Slot 1 while UFO explosion particle 3 is active in it
        lda     exp_active
        cmp     #1
        bne     @park_ufo
        lda     exp_frame + 3
        bpl     @ufo_done
@park_ufo:
        lda     #<(VRAM_SPR_ATTR + (AC_SPR_UFO * 4))
        ldx     #>(VRAM_SPR_ATTR + (AC_SPR_UFO * 4))
        jsr     vdp_set_write
        lda     #$F0
        sta     VC_DATA
@ufo_done:
        rts
@active:
        lda     #<(VRAM_SPR_ATTR + (AC_SPR_UFO * 4))
        ldx     #>(VRAM_SPR_ATTR + (AC_SPR_UFO * 4))
        jsr     vdp_set_write
        lda     ufo_y
        clc
        adc     #AC_Y_OFFSET_PX
        sta     VC_DATA                 ; +0: Y

        lda     ufo_x
        sta     VC_DATA                 ; +1: X low

        lda     #AC_PAT_UFO
        sta     VC_DATA                 ; +2: Pattern 40

        lda     ufo_x+1
        lsr
        lda     #$43                    ; Priority=1 ($40) | Sub-palette 3 ($03)
        bcc     :+
        ora     #$80
:       sta     VC_DATA                 ; +3: Attr
        rts

; update_missile_sprites - Update Slots 2..5 ($2008..$2017) for Player & Alien Missiles
update_missile_sprites:
        lda     #<(VRAM_SPR_ATTR + (AC_SPR_PMISSILE * 4))
        ldx     #>(VRAM_SPR_ATTR + (AC_SPR_PMISSILE * 4))
        jsr     vdp_set_write

        ; 1. Player Missile (Slot 2)
        lda     p_missile_active
        bne     @pm_on
        lda     #$F0
        sta     VC_DATA
        stz     VC_DATA
        stz     VC_DATA
        stz     VC_DATA
        bra     @im_slots
@pm_on:
        lda     p_missile_y
        clc
        adc     #AC_Y_OFFSET_PX
        sta     VC_DATA                 ; +0: Y

        sec
        lda     p_missile_x
        sbc     #3                      ; Center shaft (px 3..4 of tile) on p_missile_x
        sta     VC_DATA                 ; +1: X low
        lda     p_missile_x+1
        sbc     #0
        sta     tmp_x

        lda     #AC_PAT_PMISSILE
        sta     VC_DATA                 ; +2: Pattern 44

        lda     tmp_x
        lsr
        lda     #$43                    ; Priority=1 | Sub-palette 3
        bcc     :+
        ora     #$80
:       sta     VC_DATA                 ; +3: Attr

@im_slots:
        ; 2. Invader Missiles (Slots 3..5) - stream continuously
        ldx     #0
@im_loop:
        lda     im_active, x
        bne     @im_on
        lda     #$F0
        sta     VC_DATA
        stz     VC_DATA
        stz     VC_DATA
        stz     VC_DATA
        bra     @im_next

@im_on:
        txa
        asl
        tay                             ; Word offset (x * 2)

        lda     im_y, y
        clc
        adc     #AC_Y_OFFSET_PX
        sta     VC_DATA                 ; +0: Y

        sec
        lda     im_x, y
        sbc     #3                      ; Center shaft on im_x
        sta     VC_DATA                 ; +1: X low
        lda     im_x+1, y
        sbc     #0
        sta     tmp_x

        ; Pattern = AC_PAT_IMISSILE_BASE + ((im_type * 3 + frame_mod3) * 4)
        lda     im_anim_frame, x
        and     #$03
        tay
        lda     im_frame_mod3, y
        sta     tmp_y
        lda     im_type, x
        asl
        clc
        adc     im_type, x              ; im_type * 3
        clc
        adc     tmp_y                   ; 0..8
        asl
        asl                             ; * 4
        clc
        adc     #AC_PAT_IMISSILE_BASE
        sta     VC_DATA                 ; +2: Pattern

        lda     tmp_x
        lsr
        lda     #$43                    ; Priority=1 | Sub-palette 3
        bcc     :+
        ora     #$80
:       sta     VC_DATA                 ; +3: Attr

@im_next:
        inx
        cpx     #3
        bne     @im_loop
        rts

; ==============================================================================
; Gameplay Layer Visibility & Bunker Shield Tile Sync
; ==============================================================================

; graphics_hide_gameplay - Park all 64 sprites and reset Layer 1 rows 19..20 to HUD sub-palette
graphics_hide_gameplay:
        ; 1. Park all 64 sprites ($2000..$20FF)
        lda     #<VRAM_SPR_ATTR
        ldx     #>VRAM_SPR_ATTR
        jsr     vdp_set_write
        ldx     #64
        lda     #$F0
@hide_spr:
        sta     VC_DATA
        stz     VC_DATA
        stz     VC_DATA
        stz     VC_DATA
        dex
        bne     @hide_spr

        ; 2. Reset Layer 1 Attribute Table rows 21..22 ($1800 + 21 * 40 = $1B48, 80 bytes) to $00
        lda     #<(VRAM_L1_ATTR + (21 * 40))
        ldx     #>(VRAM_L1_ATTR + (21 * 40))
        jsr     vdp_set_write
        ldx     #80
        lda     #$00
@clr_sh_attr:
        sta     VC_DATA
        dex
        bne     @clr_sh_attr
        rts

; graphics_show_gameplay - Place 24 Bunker Shield Tiles (128..151) on Layer 1 rows 21..22
graphics_show_gameplay:
        ; Place 4 bunkers at cols 5..7, 14..16, 23..25, 32..34 on logical rows 19 & 20
        lda     #AC_TILE_SHIELD_BASE    ; Tile 128
        sta     loop_cnt                ; Next shield tile index (128..151)
        ldx     #0                      ; Bunker index 0..3
@bunker_map_loop:
        phx
        ; --- Top Half of Bunker (Logical Row 19 / Screen Row 21) ---
        lda     bunker_tile_cols, x
        ldx     #19
        jsr     l1_name_addr
        sta     tmp1
        stx     tmp1+1
        jsr     vdp_set_write
        ldy     #3
@top_name:
        lda     loop_cnt
        sta     VC_DATA
        inc     loop_cnt
        dey
        bne     @top_name

        ; Set Sub-palette 4 ($04) in Layer 1 Attr Table ($1800 = $1000 + $0800)
        lda     tmp1
        pha
        lda     tmp1+1
        clc
        adc     #$08
        tax
        pla
        jsr     vdp_set_write
        lda     #$04                    ; Sub-palette 4 (Bunker Green)
        sta     VC_DATA
        sta     VC_DATA
        sta     VC_DATA

        ; --- Bottom Half of Bunker (Logical Row 20 / Screen Row 22) ---
        plx
        phx
        lda     bunker_tile_cols, x
        ldx     #20
        jsr     l1_name_addr
        sta     tmp1
        stx     tmp1+1
        jsr     vdp_set_write
        ldy     #3
@bot_name:
        lda     loop_cnt
        sta     VC_DATA
        inc     loop_cnt
        dey
        bne     @bot_name

        lda     tmp1
        pha
        lda     tmp1+1
        clc
        adc     #$08
        tax
        pla
        jsr     vdp_set_write
        lda     #$04                    ; Sub-palette 4
        sta     VC_DATA
        sta     VC_DATA
        sta     VC_DATA

        plx
        inx
        cpx     #4
        bne     @bunker_map_loop
        rts

; hal_select_shields - No-op on AC6502 (shield_ram_buf is always in main RAM)
hal_select_shields:
        rts

; update_explosion_sprites - Update Slots 61..63 + Slot 1 (UFO) or Slot 0 (Tank)
update_explosion_sprites:
        ; 1. Stream explosion particles 0..2 into Slots 61..63 ($20F4..$20FF)
        lda     #<(VRAM_SPR_ATTR + (AC_SPR_EXP0 * 4))
        ldx     #>(VRAM_SPR_ATTR + (AC_SPR_EXP0 * 4))
        jsr     vdp_set_write

        ldx     #0
@exp_stream_loop:
        jsr     ac_write_exp_slot
        inx
        cpx     #3
        bne     @exp_stream_loop

        ; 2. Route particle 3 to Slot 1 (UFO burst) or Slot 0 (Tank burst)
        lda     exp_active
        beq     @exp_sync_shared_off
        cmp     #2
        beq     @exp_slot3_tank

        ; UFO burst: particle 3 uses Slot 1 ($2004) while active
        lda     exp_frame + 3
        bmi     @exp_park_ufo_slot
        lda     #<(VRAM_SPR_ATTR + (AC_SPR_UFO * 4))
        ldx     #>(VRAM_SPR_ATTR + (AC_SPR_UFO * 4))
        jsr     vdp_set_write
        ldx     #3
        jmp     ac_write_exp_slot
@exp_park_ufo_slot:
        jmp     update_ufo_sprite

@exp_slot3_tank:
        ; Tank burst: particle 3 uses Slot 0 ($2000) while active
        lda     exp_frame + 3
        bmi     @exp_park_tank_slot
        lda     #<(VRAM_SPR_ATTR + (AC_SPR_TANK * 4))
        ldx     #>(VRAM_SPR_ATTR + (AC_SPR_TANK * 4))
        jsr     vdp_set_write
        ldx     #3
        jmp     ac_write_exp_slot
@exp_park_tank_slot:
        jmp     update_player_sprite

@exp_sync_shared_off:
        jsr     update_player_sprite
        jmp     update_ufo_sprite

; Write 4-byte PICOVDP sprite attribute entry for explosion particle X to VC_DATA
; Preserves: X
ac_write_exp_slot:
        lda     exp_active
        beq     @park_exp
        lda     exp_frame, x
        bmi     @park_exp

        lda     exp_y_lo, x
        clc
        adc     #AC_Y_OFFSET_PX
        sta     VC_DATA                 ; +0: Y

        lda     exp_x_lo, x
        sta     VC_DATA                 ; +1: X low

        lda     exp_frame, x
        asl
        asl                             ; frame * 4
        sta     tmp_y
        lda     exp_active
        cmp     #2
        beq     @tank_pat
        lda     #AC_PAT_EXP_UFO_BASE
        bra     @emit_pat
@tank_pat:
        lda     #AC_PAT_EXP_TANK_BASE
@emit_pat:
        clc
        adc     tmp_y
        sta     VC_DATA                 ; +2: Pattern

        lda     exp_x_hi, x
        lsr                             ; Bit 0 (X bit 8) -> Carry
        lda     #$43                    ; Priority=1 ($40) | Sub-palette 3 ($03)
        bcc     :+
        ora     #$80
:       sta     VC_DATA                 ; +3: Attr
        rts

@park_exp:
        lda     #$F0
        sta     VC_DATA
        stz     VC_DATA
        stz     VC_DATA
        stz     VC_DATA
        rts

; hal_sync_shields - Convert all 4 bunkers from 2bpp shield_ram_buf to 4bpp tiles 128..151 ($9000)
hal_sync_shields:
        ldx     #0
@sync_all_loop:
        phx
        txa
        jsr     ac_sync_one_bunker
        plx
        inx
        cpx     #4
        bne     @sync_all_loop
        rts

; hal_sync_shield_crater - Sync only the bunker hit by (shield_px_x, shield_px_y)
hal_sync_shield_crater:
        lda     shield_px_x+1
        bne     @bunker_3
        lda     shield_px_x
        cmp     #96
        bcc     @bunker_0
        cmp     #168
        bcc     @bunker_1
        cmp     #240
        bcc     @bunker_2
@bunker_3:
        lda     #3
        jmp     ac_sync_one_bunker
@bunker_0:
        lda     #0
        jmp     ac_sync_one_bunker
@bunker_1:
        lda     #1
        jmp     ac_sync_one_bunker
@bunker_2:
        lda     #2
        jmp     ac_sync_one_bunker

; Sync bunker A (0..3) from shield_ram_buf to Layer 1 Pattern VRAM ($9000 + A * 192)
; Preserves: tmp1, tmp2 (in case called during low-invader erosion loop)
ac_sync_one_bunker:
        tax                             ; X = bunker index 0..3
        lda     tmp1
        pha
        lda     tmp1+1
        pha
        lda     tmp2
        pha
        lda     tmp2+1
        pha

        ; 1. Set VDP write address to $9000 + bunker * 192
        ; 192 = $C0: offsets are $9000, $90C0, $9180, $9240
        txa
        asl                             ; Word index
        tay
        lda     bunker_vram_addrs, y
        pha
        lda     bunker_vram_addrs+1, y
        pha
        lda     bunker_buf_cols, x
        sta     tmp2                    ; Base byte column in shield_ram_buf (10, 28, 46, 64)
        plx                             ; X = VRAM high
        pla                             ; A = VRAM low
        jsr     vdp_set_write

        ; 2. Top 3 tiles (shield rows rel_y = 8..15, base $0280 + shield_ram_buf)
        lda     #<(SHIELD_BUF_BASE + $0280)
        clc
        adc     tmp2
        sta     tmp1
        lda     #>(SHIELD_BUF_BASE + $0280)
        adc     #0
        sta     tmp1+1
        jsr     ac_stream_3_shield_tiles

        ; 3. Bottom 3 tiles (shield rows rel_y = 16..23, base $0500 + shield_ram_buf)
        lda     #<(SHIELD_BUF_BASE + $0500)
        clc
        adc     tmp2
        sta     tmp1
        lda     #>(SHIELD_BUF_BASE + $0500)
        adc     #0
        sta     tmp1+1
        jsr     ac_stream_3_shield_tiles

        pla
        sta     tmp2+1
        pla
        sta     tmp2
        pla
        sta     tmp1+1
        pla
        sta     tmp1
        rts

bunker_vram_addrs:
        .word   $9000, $90C0, $9180, $9240

; Stream 3 horizontally adjacent 8x8 shield tiles (col 0, col 1, col 2) starting at row pointer tmp1
ac_stream_3_shield_tiles:
        ldx     #0                      ; Tile column 0..2 (byte offset 0, 2, 4)
@tile_col_loop:
        phx
        ; Copy tmp1 + x to ptr1
        txa
        clc
        adc     tmp1
        sta     ptr1
        lda     tmp1+1
        adc     #0
        sta     ptr1+1

        ldx     #8                      ; 8 scanlines per tile
@scanline_loop:
        ldy     #0
        lda     (ptr1), y
        jsr     ac_write_2bpp_to_4bpp
        ldy     #1
        lda     (ptr1), y
        jsr     ac_write_2bpp_to_4bpp

        ; Advance ptr1 by 80 bytes (next shield row)
        lda     ptr1
        clc
        adc     #80
        sta     ptr1
        bcc     :+
        inc     ptr1+1
:
        dex
        bne     @scanline_loop

        plx
        inx
        inx                             ; Next tile column (+2 bytes in 2bpp)
        cpx     #6
        bne     @tile_col_loop
        rts

; Convert 1 byte of 2bpp (%p0p0p1p1p2p2p3p3) in A to 2 bytes of 4bpp and write to VC_DATA
ac_write_2bpp_to_4bpp:
        pha
        lsr
        lsr
        and     #$30                    ; p0 in bits 5:4
        sta     tmp_x
        pla
        pha
        lsr
        lsr
        lsr
        lsr
        and     #$03                    ; p1 in bits 1:0
        ora     tmp_x
        sta     VC_DATA                 ; Write pixels 0 & 1
        pla
        pha
        asl
        asl
        and     #$30                    ; p2 in bits 5:4
        sta     tmp_x
        pla
        and     #$03                    ; p3 in bits 1:0
        ora     tmp_x
        sta     VC_DATA                 ; Write pixels 2 & 3
        rts

