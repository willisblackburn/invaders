; ==============================================================================
; src/ufo.s - Mystery Flying Saucer Subsystem & Row 2 Score Popup
; ==============================================================================

.export ufo_init, ufo_update, ufo_show_popup, ufo_clear_popup

UFO_POPUP_ROW       = 2                 ; Layer 0 Row 2 (Y=16..23, below HUD scores)
UFO_POPUP_DURATION  = 60                ; 1.0 second at 60 Hz

; 4-byte aligned NUL-terminated popup strings indexed by ufo_score_idx * 4
ufo_popup_table:
        .byte   " 50", 0
        .byte   "100", 0
        .byte   "150", 0
        .byte   "300", 0

ufo_init:
        stz     ufo_active
        stz     ufo_dir
        lda     #<UFO_LOGICAL_Y
        sta     ufo_y
        stz     ufo_y+1
        lda     #<600                   ; ~10 seconds initial delay at 60 Hz
        sta     ufo_timer
        lda     #>600
        sta     ufo_timer+1

        jsr     ufo_clear_popup
        stz     ufo_score_idx
        lda     #1
        sta     ufo_score_col

        jsr     sfx_stop_ufo
        jsr     update_ufo_sprite
        rts

; ==============================================================================
; ufo_show_popup - Display Mystery UFO point value on Layer 0 Row 2
; Input: A = score table index (0..3 -> " 50", "100", "150", "300")
; ==============================================================================
ufo_show_popup:
        pha
        ; Erase any prior active popup before moving ufo_score_col
        lda     ufo_score_timer
        beq     :+
        jsr     ufo_clear_popup
:       pla
        and     #$03
        sta     ufo_score_idx

        ; Copy 3-char string + NUL into str_ufo_popup
        asl
        asl                             ; idx * 4
        tax
        ldy     #0
@copy_popup:
        lda     ufo_popup_table, x
        sta     str_ufo_popup, y
        inx
        iny
        cpy     #4
        bne     @copy_popup

        ; Compute clamped column: clamp(ufo_x >> 3, 1, 36)
        lda     ufo_x+1
        bmi     @col_min
        lsr                             ; Bit 0 of high byte -> Carry
        lda     ufo_x
        ror                             ; / 2
        lsr                             ; / 4
        lsr                             ; / 8 (0..39)
        beq     @col_min
        cmp     #37
        bcc     @col_ready
        lda     #36
        bra     @col_ready
@col_min:
        lda     #1
@col_ready:
        sta     ufo_score_col

        lda     #UFO_POPUP_DURATION
        sta     ufo_score_timer

.ifndef __TEST__
        lda     #<str_ufo_popup
        sta     ptr1
        lda     #>str_ufo_popup
        sta     ptr1+1
        lda     ufo_score_col
        ldx     #UFO_POPUP_ROW
        jsr     draw_string_l0
.endif
        rts

; ==============================================================================
; ufo_clear_popup - Erase active Mystery UFO popup from str_ufo_popup & Row 2
; ==============================================================================
ufo_clear_popup:
        lda     #' '
        sta     str_ufo_popup + 0
        sta     str_ufo_popup + 1
        sta     str_ufo_popup + 2
        stz     str_ufo_popup + 3

        lda     ufo_score_timer
        beq     @clear_done
        stz     ufo_score_timer
        bra     ufo_erase_popup_l0
@clear_done:
        rts

ufo_erase_popup_l0:
.ifndef __TEST__
        lda     #<str_ufo_popup
        sta     ptr1
        lda     #>str_ufo_popup
        sta     ptr1+1
        lda     ufo_score_col
        ldx     #UFO_POPUP_ROW
        jsr     draw_string_l0
.endif
        rts

ufo_update:
        ; Handle popup score display timer & erase on expiry
        lda     ufo_score_timer
        beq     @popup_done
        dec     ufo_score_timer
        bne     @popup_done
        lda     #' '
        sta     str_ufo_popup + 0
        sta     str_ufo_popup + 1
        sta     str_ufo_popup + 2
        stz     str_ufo_popup + 3
        jsr     ufo_erase_popup_l0
@popup_done:
        ; If inactive, count down spawn timer
        lda     ufo_active
        bne     @active_flight

        sec
        lda     ufo_timer
        sbc     #1
        sta     ufo_timer
        lda     ufo_timer+1
        sbc     #0
        sta     ufo_timer+1

        lda     ufo_timer
        ora     ufo_timer+1
        bne     @done

        ; Timer expired: spawn UFO across top row
        lda     #1
        sta     ufo_active

        ; Alternate flight direction
        lda     ufo_dir
        eor     #1
        sta     ufo_dir
        bne     @spawn_right_side

@spawn_left_side:
        stz     ufo_x
        stz     ufo_x+1
        jmp     @spawn_finish

@spawn_right_side:
        lda     #<320
        sta     ufo_x
        lda     #>320
        sta     ufo_x+1

@spawn_finish:
        lda     #<UFO_LOGICAL_Y
        sta     ufo_y
        stz     ufo_y+1

        jsr     sfx_start_ufo
        jsr     update_ufo_sprite
        rts

@active_flight:
        lda     ufo_dir
        bne     @fly_left

@fly_right:
        clc
        lda     ufo_x
        adc     #1
        sta     ufo_x
        bcc     :+
        inc     ufo_x+1
:
        ; Check if reached right border (X >= 320)
        lda     ufo_x+1
        beq     @flight_ok
        lda     ufo_x
        cmp     #64                     ; 256 + 64 = 320
        bcc     @flight_ok
        jmp     @despawn

@fly_left:
        sec
        lda     ufo_x
        sbc     #1
        sta     ufo_x
        bcs     :+
        dec     ufo_x+1
:
        ; Check if reached left border offscreen (logical X < -16 / screen X < 8)
        lda     ufo_x+1
        bpl     @flight_ok
        cmp     #$FF
        bne     @despawn
        lda     ufo_x
        cmp     #$F0                    ; -16 in 16-bit ($FFF0)
        bcc     @despawn
        bra     @flight_ok

@despawn:
        stz     ufo_active
        jsr     sfx_stop_ufo

        ; Reset spawn countdown timer to ~900 frames (15 seconds)
        lda     #<900
        sta     ufo_timer
        lda     #>900
        sta     ufo_timer+1

@flight_ok:
        jsr     update_ufo_sprite

@done:
        rts
