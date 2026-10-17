; ==============================================================================
; src/ufo.s - Mystery Flying Saucer Subsystem
; ==============================================================================

.export ufo_init, ufo_update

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
        stz     ufo_score_timer
        stz     ufo_last_score

        jsr     sfx_stop_ufo
        jsr     update_ufo_sprite
        rts

ufo_update:
        ; Handle popup score display timer
        lda     ufo_score_timer
        beq     :+
        dec     ufo_score_timer
:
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
