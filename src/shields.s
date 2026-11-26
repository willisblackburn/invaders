; ==============================================================================
; src/shields.s - 2bpp Bunker Bitmap Erosion & Collision Detection
; ==============================================================================

; Initializes and populates the 4 pristine bunker shields in shield buffer
shields_init:
        jsr     hal_select_shields

        ; 1. Clear all 2560 bytes of shield buffer (SHIELD_BUF_BASE..+$9FF) to 0
        lda     #<SHIELD_BUF_BASE
        sta     ptr1
        lda     #>SHIELD_BUF_BASE
        sta     ptr1+1
        ldx     #10                     ; 10 pages x 256 bytes = 2560 bytes
        ldy     #0
@clear_page:
        lda     #0
@clear_byte:
        sta     (ptr1), y
        iny
        bne     @clear_byte
        inc     ptr1+1
        dex
        bne     @clear_page

        ; 2. Populate 4 pristine bunkers centered at logical X=40, 112, 184, 256
        ; Bunker dimensions: 24 pixels (6 bytes) x 16 rows high, placed at vertical row 8
        ldx     #0                      ; Row counter (0..15)
@row_loop:
        ; Lookup row address in shield buffer
        txa
        asl                             ; Word index
        tay
        lda     bunker_row_addr_table, y
        sta     ptr1
        lda     bunker_row_addr_table+1, y
        sta     ptr1+1

        ; Compute template pointer: shield_bunker_template + row * 6
        txa
        asl                             ; x * 2
        sta     tmp2
        asl                             ; x * 4
        clc
        adc     tmp2                    ; x * 6
        adc     #<shield_bunker_template
        sta     ptr2
        lda     #>shield_bunker_template
        adc     #0
        sta     ptr2+1

        ; Copy 6 bytes of row pattern to all 4 bunkers simultaneously
        lda     #0
        sta     loop_cnt                ; Byte offset within row (0..5)
@byte_loop:
        ldy     loop_cnt
        lda     (ptr2), y               ; Read template byte
        sta     scratch_byte

        ; Bunker 0: byte column 10 + loop_cnt (X = 40..63)
        clc
        lda     loop_cnt
        adc     #10
        tay
        lda     scratch_byte
        sta     (ptr1), y

        ; Bunker 1: byte column 28 + loop_cnt (X = 112..135)
        clc
        lda     loop_cnt
        adc     #28
        tay
        lda     scratch_byte
        sta     (ptr1), y

        ; Bunker 2: byte column 46 + loop_cnt (X = 184..207)
        clc
        lda     loop_cnt
        adc     #46
        tay
        lda     scratch_byte
        sta     (ptr1), y

        ; Bunker 3: byte column 64 + loop_cnt (X = 256..279)
        clc
        lda     loop_cnt
        adc     #64
        tay
        lda     scratch_byte
        sta     (ptr1), y

        inc     loop_cnt
        lda     loop_cnt
        cmp     #6
        bne     @byte_loop

        inx                             ; Next row
        cpx     #16
        bne     @row_loop

        jsr     hal_sync_shields
        rts

; Table of base addresses for bunker rows 0..15 (SHIELD_BUF_BASE + 640 + r * 80)
bunker_row_addr_table:
        .word   SHIELD_BUF_BASE + $0280, SHIELD_BUF_BASE + $02D0, SHIELD_BUF_BASE + $0320, SHIELD_BUF_BASE + $0370
        .word   SHIELD_BUF_BASE + $03C0, SHIELD_BUF_BASE + $0410, SHIELD_BUF_BASE + $0460, SHIELD_BUF_BASE + $04B0
        .word   SHIELD_BUF_BASE + $0500, SHIELD_BUF_BASE + $0550, SHIELD_BUF_BASE + $05A0, SHIELD_BUF_BASE + $05F0
        .word   SHIELD_BUF_BASE + $0640, SHIELD_BUF_BASE + $0690, SHIELD_BUF_BASE + $06E0, SHIELD_BUF_BASE + $0730

; 32-row base address lookup table for Shield buffer (SHIELD_BUF_BASE + rel_y * 80)
shield_row_lut:
        .word   SHIELD_BUF_BASE + $0000, SHIELD_BUF_BASE + $0050, SHIELD_BUF_BASE + $00A0, SHIELD_BUF_BASE + $00F0
        .word   SHIELD_BUF_BASE + $0140, SHIELD_BUF_BASE + $0190, SHIELD_BUF_BASE + $01E0, SHIELD_BUF_BASE + $0230
        .word   SHIELD_BUF_BASE + $0280, SHIELD_BUF_BASE + $02D0, SHIELD_BUF_BASE + $0320, SHIELD_BUF_BASE + $0370
        .word   SHIELD_BUF_BASE + $03C0, SHIELD_BUF_BASE + $0410, SHIELD_BUF_BASE + $0460, SHIELD_BUF_BASE + $04B0
        .word   SHIELD_BUF_BASE + $0500, SHIELD_BUF_BASE + $0550, SHIELD_BUF_BASE + $05A0, SHIELD_BUF_BASE + $05F0
        .word   SHIELD_BUF_BASE + $0640, SHIELD_BUF_BASE + $0690, SHIELD_BUF_BASE + $06E0, SHIELD_BUF_BASE + $0730
        .word   SHIELD_BUF_BASE + $0780, SHIELD_BUF_BASE + $07D0, SHIELD_BUF_BASE + $0820, SHIELD_BUF_BASE + $0870
        .word   SHIELD_BUF_BASE + $08C0, SHIELD_BUF_BASE + $0910, SHIELD_BUF_BASE + $0960, SHIELD_BUF_BASE + $09B0

pixel_mask_table:
        .byte   %11000000       ; Pixel 0 (X % 4 = 0)
        .byte   %00110000       ; Pixel 1 (X % 4 = 1)
        .byte   %00001100       ; Pixel 2 (X % 4 = 2)
        .byte   %00000011       ; Pixel 3 (X % 4 = 3)

pixel_inv_mask_table:
        .byte   %00111111       ; Clear Pixel 0
        .byte   %11001111       ; Clear Pixel 1
        .byte   %11110011       ; Clear Pixel 2
        .byte   %11111100       ; Clear Pixel 3

; Check if logical coordinate (shield_px_x, shield_px_y) hits a bunker pixel
; Accounts for 2px missile width: checks (shield_px_x, shield_px_y),
; and if empty, checks (shield_px_x + 1, shield_px_y).
; Inputs: shield_px_x (0..319), shield_px_y (144..175)
; Returns: Carry set if hit, Carry clear if miss
shield_check_collision:
        jsr     shield_check_single_pixel
        bcs     @hit                    ; Hit at shield_px_x!

        ; If empty, check shield_px_x + 1
        inc     shield_px_x
        bne     :+
        inc     shield_px_x+1
:
        jsr     shield_check_single_pixel
        php                             ; Save carry flag from second check
        ; Restore shield_px_x
        lda     shield_px_x
        bne     :+
        dec     shield_px_x+1
:       dec     shield_px_x
        plp                             ; Restore carry flag
@hit:
        rts

shield_check_single_pixel:
        ; 1. Vertical range check: SHIELD_TOP_Y (144) to SHIELD_BOTTOM_Y (175)
        lda     shield_px_y+1
        bne     @out_of_bounds
        lda     shield_px_y
        cmp     #SHIELD_TOP_Y
        bcc     @out_of_bounds
        cmp     #(SHIELD_BOTTOM_Y + 1)
        bcs     @out_of_bounds

        ; 2. Horizontal range check: 0..319
        lda     shield_px_x+1
        beq     @x_in_range             ; 0..255 is safe
        cmp     #1
        bne     @out_of_bounds          ; > 511
        lda     shield_px_x
        cmp     #64                     ; 256 + 64 = 320
        bcs     @out_of_bounds
@x_in_range:

        ; 3. Setup shield buffer access
        jsr     hal_select_shields

        ; 4. Compute row base pointer: shield_row_lut[(Y - 144) * 2]
        lda     shield_px_y
        sec
        sbc     #SHIELD_TOP_Y
        asl
        tax
        lda     shield_row_lut, x
        sta     ptr1
        lda     shield_row_lut+1, x
        sta     ptr1+1

        ; 5. Compute byte offset (X / 4) and pixel in byte (X % 4)
        lda     shield_px_x
        and     #$03
        sta     tmp_x                   ; pixel index (0..3)

        lda     shield_px_x+1
        lsr                             ; high bit into Carry
        lda     shield_px_x
        ror                             ; C into bit 7, shift right
        lsr                             ; shift right again -> X / 4 (0..79)
        tay                             ; Y = byte offset within row

        ; 6. Read 2bpp byte and test pixel mask
        lda     (ptr1), y
        ldx     tmp_x
        and     pixel_mask_table, x
        beq     @pixel_empty

        sec                             ; Carry set = Hit!
        rts

@pixel_empty:
@out_of_bounds:
        clc                             ; Carry clear = Miss!
        rts

; Erode crater zeros into shield bitmap at (shield_px_x, shield_px_y)
; Inputs: shield_px_x, shield_px_y, crater_type (0=upward, 1=downward)
shield_erode_crater:
        jsr     hal_select_shields

        lda     crater_type
        bne     @erode_downward

        ; Upward crater (Player missile hitting shield upwards)
        ; Rows: dy = 0, -1, -2, -3
        lda     shield_px_y
        sta     tmp2
        lda     shield_px_y+1
        sta     tmp2+1
        jsr     @clear_crater_row_2px   ; Row 0: dy = 0, dx = -1..0

        sec
        lda     tmp2
        sbc     #1
        sta     tmp2
        bcs     :+
        dec     tmp2+1
:       jsr     @clear_crater_row_4px   ; Row -1: dy = -1, dx = -2..1

        sec
        lda     tmp2
        sbc     #1
        sta     tmp2
        bcs     :+
        dec     tmp2+1
:       jsr     @clear_crater_row_4px   ; Row -2: dy = -2, dx = -2..1

        sec
        lda     tmp2
        sbc     #1
        sta     tmp2
        bcs     :+
        dec     tmp2+1
:       jsr     @clear_crater_row_2px   ; Row -3: dy = -3, dx = -1..0
        jsr     hal_sync_shield_crater
        rts

@erode_downward:
        ; Downward crater (Invader missile hitting shield downwards)
        ; Rows: dy = 0, 1, 2, 3
        lda     shield_px_y
        sta     tmp2
        lda     shield_px_y+1
        sta     tmp2+1
        jsr     @clear_crater_row_2px   ; Row 0: dy = 0, dx = -1..0

        clc
        lda     tmp2
        adc     #1
        sta     tmp2
        bcc     :+
        inc     tmp2+1
:       jsr     @clear_crater_row_4px   ; Row 1: dy = 1, dx = -2..1

        clc
        lda     tmp2
        adc     #1
        sta     tmp2
        bcc     :+
        inc     tmp2+1
:       jsr     @clear_crater_row_4px   ; Row 2: dy = 2, dx = -2..1

        clc
        lda     tmp2
        adc     #1
        sta     tmp2
        bcc     :+
        inc     tmp2+1
:       jsr     @clear_crater_row_2px   ; Row 3: dy = 3, dx = -1..0
        jsr     hal_sync_shield_crater
        rts

; Helpers to clear crater rows:
; @clear_crater_row_2px: clears dx = -1, 0, 1 at Y = tmp2
@clear_crater_row_2px:
        ; Clear (shield_px_x - 1, tmp2)
        sec
        lda     shield_px_x
        sbc     #1
        sta     tmp1
        lda     shield_px_x+1
        sbc     #0
        sta     tmp1+1
        jsr     shield_clear_single_pixel

        ; Clear (shield_px_x, tmp2)
        lda     shield_px_x
        sta     tmp1
        lda     shield_px_x+1
        sta     tmp1+1
        jsr     shield_clear_single_pixel

        ; Clear (shield_px_x + 1, tmp2)
        clc
        lda     shield_px_x
        adc     #1
        sta     tmp1
        lda     shield_px_x+1
        adc     #0
        sta     tmp1+1
        jsr     shield_clear_single_pixel
        rts

; @clear_crater_row_4px: clears dx = -2, -1, 0, 1 at Y = tmp2
@clear_crater_row_4px:
        sec
        lda     shield_px_x
        sbc     #2
        sta     tmp1
        lda     shield_px_x+1
        sbc     #0
        sta     tmp1+1
        jsr     shield_clear_single_pixel

        sec
        lda     shield_px_x
        sbc     #1
        sta     tmp1
        lda     shield_px_x+1
        sbc     #0
        sta     tmp1+1
        jsr     shield_clear_single_pixel

        lda     shield_px_x
        sta     tmp1
        lda     shield_px_x+1
        sta     tmp1+1
        jsr     shield_clear_single_pixel

        clc
        lda     shield_px_x
        adc     #1
        sta     tmp1
        lda     shield_px_x+1
        adc     #0
        sta     tmp1+1
        jsr     shield_clear_single_pixel
        rts

; Clear single 2bpp pixel at (tmp1, tmp2)
shield_clear_single_pixel:
        ; Vertical check
        lda     tmp2+1
        bne     @skip_pixel
        lda     tmp2
        cmp     #SHIELD_TOP_Y
        bcc     @skip_pixel
        cmp     #(SHIELD_BOTTOM_Y + 1)
        bcs     @skip_pixel

        ; Horizontal check
        lda     tmp1+1
        beq     @x_ok
        cmp     #1
        bne     @skip_pixel
        lda     tmp1
        cmp     #64
        bcs     @skip_pixel
@x_ok:
        ; Row pointer
        lda     tmp2
        sec
        sbc     #SHIELD_TOP_Y
        asl
        tax
        lda     shield_row_lut, x
        sta     ptr1
        lda     shield_row_lut+1, x
        sta     ptr1+1

        ; X offset & pixel mask
        lda     tmp1
        and     #$03
        sta     tmp_x

        lda     tmp1+1
        lsr
        lda     tmp1
        ror
        lsr
        tay                             ; Byte offset

        ; Clear pixel in VRAM
        lda     (ptr1), y
        ldx     tmp_x
        and     pixel_inv_mask_table, x
        sta     (ptr1), y

@skip_pixel:
        rts

; ==============================================================================
; shield_erode_low_invaders - Erode bunker pixels touched by low-flying invaders
; ==============================================================================
.export shield_erode_low_invaders
shield_erode_low_invaders:
        jsr     hal_select_shields

        ldx     #0                      ; Invader index (0..54)
@inv_loop:
        lda     invader_alive_grid, x
        beq     @next_inv

        lda     invader_pos_y, x
        cmp     #(SHIELD_BOTTOM_Y + 1)
        bcs     @next_inv
        cmp     #(SHIELD_TOP_Y - 7)
        bcc     @next_inv

        ; Invader overlaps shield band!
        stx     scratch_byte

        ; Determine start row: max(SHIELD_TOP_Y, invader_pos_y)
        lda     invader_pos_y, x
        cmp     #SHIELD_TOP_Y
        bcs     :+
        lda     #SHIELD_TOP_Y
:       sta     ptr2                    ; Start Y

        ; Determine end row: min(SHIELD_BOTTOM_Y, invader_pos_y + 7)
        ldx     scratch_byte
        lda     invader_pos_y, x
        clc
        adc     #7
        cmp     #SHIELD_BOTTOM_Y
        bcc     :+
        lda     #SHIELD_BOTTOM_Y
:       sta     ptr2+1                  ; End Y

@row_loop:
        lda     ptr2
        sta     tmp2
        stz     tmp2+1

        ; For this row, clear from X to X + 11
        ldx     scratch_byte
        lda     invader_pos_x, x
        sta     tmp1
        lda     invader_pos_x_hi, x
        sta     tmp1+1
        ldy     #12                     ; 12 pixels wide
@px_loop:
        phy
        jsr     shield_clear_single_pixel
        ply
        inc     tmp1
        bne     :+
        inc     tmp1+1
:       dey
        bne     @px_loop

        lda     ptr2
        cmp     ptr2+1
        beq     @inv_done
        inc     ptr2
        jmp     @row_loop

@inv_done:
        ldx     scratch_byte

@next_inv:
        inx
        cpx     #INVADERS_TOTAL
        bne     @inv_loop
        jsr     hal_sync_shields
        rts

bunker_col_offsets:
        .byte   10, 28, 46, 64

; ==============================================================================
; shields_save_bunkers
; Copy all 4 bunker regions (16 rows x 4 bunkers x 6 bytes = 384 bytes) from
; SHIELD_BUF_BASE into p_saved_shield_bunkers.
; ==============================================================================
shields_save_bunkers:
        jsr     hal_select_shields
        lda     #<p_saved_shield_bunkers
        sta     ptr2
        lda     #>p_saved_shield_bunkers
        sta     ptr2+1

        stz     tmp_x                   ; Row counter (0..15)
@save_row_loop:
        lda     tmp_x
        asl
        tay
        lda     bunker_row_addr_table, y
        sta     ptr1
        lda     bunker_row_addr_table+1, y
        sta     ptr1+1

        stz     tmp_y                   ; Bunker index (0..3)
@save_bunker_loop:
        ldx     tmp_y
        lda     bunker_col_offsets, x
        tay                             ; Y = starting byte offset in row
        lda     #6
        sta     loop_cnt                ; 6 bytes per bunker row
@save_byte_loop:
        lda     (ptr1), y
        sta     (ptr2)
        iny
        inc     ptr2
        bne     :+
        inc     ptr2+1
:       dec     loop_cnt
        bne     @save_byte_loop

        inc     tmp_y
        lda     tmp_y
        cmp     #4
        bne     @save_bunker_loop

        inc     tmp_x
        lda     tmp_x
        cmp     #16
        bne     @save_row_loop
        rts

; ==============================================================================
; shields_swap_bunkers
; Swap all 4 bunker regions (384 bytes) between SHIELD_BUF_BASE and
; p_saved_shield_bunkers, then sync to video hardware.
; ==============================================================================
shields_swap_bunkers:
        jsr     hal_select_shields
        lda     #<p_saved_shield_bunkers
        sta     ptr2
        lda     #>p_saved_shield_bunkers
        sta     ptr2+1

        stz     tmp_x                   ; Row counter (0..15)
@swap_row_loop:
        lda     tmp_x
        asl
        tay
        lda     bunker_row_addr_table, y
        sta     ptr1
        lda     bunker_row_addr_table+1, y
        sta     ptr1+1

        stz     tmp_y                   ; Bunker index (0..3)
@swap_bunker_loop:
        ldx     tmp_y
        lda     bunker_col_offsets, x
        tay                             ; Y = starting byte offset in row
        lda     #6
        sta     loop_cnt                ; 6 bytes per bunker row
@swap_byte_loop:
        lda     (ptr1), y
        sta     scratch_byte
        lda     (ptr2)
        sta     (ptr1), y
        lda     scratch_byte
        sta     (ptr2)
        iny
        inc     ptr2
        bne     :+
        inc     ptr2+1
:       dec     loop_cnt
        bne     @swap_byte_loop

        inc     tmp_y
        lda     tmp_y
        cmp     #4
        bne     @swap_bunker_loop

        inc     tmp_x
        lda     tmp_x
        cmp     #16
        bne     @swap_row_loop

        jsr     hal_sync_shields
        rts

