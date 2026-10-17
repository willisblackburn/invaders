; ==============================================================================
; src/player.s - Player Tank Movement, Bounds Checking, and Keyboard Input
; ==============================================================================

.export player_init, player_read_controls, player_move_left, player_move_right, player_kill

player_init:
        lda     #<((LOGICAL_WIDTH / 2) - 8)
        sta     player_x
        stz     player_x+1
        lda     #<TANK_LOGICAL_Y
        sta     player_y
        stz     player_y+1
        lda     #1
        sta     player_alive
        stz     player_die_timer

        jsr     update_player_sprite
        rts

; Read Hardware Keyboard Matrix via Window D ($E0)
player_read_controls:
        lda     player_alive
        bne     @alive

        ; Tank is exploding: update countdown
        lda     player_die_timer
        beq     :+
        dec     player_die_timer
:       rts

@alive:
        ; Map Window D to Hardware Keyboard Matrix ($E0000)
        lda     #BANK_KEYBOARD
        sta     BANK_SELECT_D

        ; 1. Check Left Arrow: Key 48 (Reg $D08C, Bit 0)
        lda     $D08C
        lsr     A
        bcc     :+
        jsr     player_move_left
:
        ; 2. Check Right Arrow: Key 50 (Reg $D08C, Bit 2)
        lda     $D08C
        and     #$04
        beq     :+
        jsr     player_move_right
:
        ; 3. Check Space or Shift (Fire): Key 45 (Reg $D08B, Bit 5) or Shift (Reg $D089, Bit 7)
        lda     $D08B
        and     #$20
        bne     @do_fire
        lda     $D089
        bmi     @do_fire
        jmp     :+
@do_fire:
        jsr     player_missile_fire
:
        ; Restore Window D to VCGA Registers ($B0000)
        lda     #BANK_VCGA
        sta     BANK_SELECT_D

        ; Update Player Tank Sprite in VCGA
        jsr     update_player_sprite
        rts

player_move_left:
        sec
        lda     player_x
        sbc     #TANK_SPEED
        sta     player_x
        bcs     :+
        dec     player_x+1
:
        ; Clamp position to TANK_MIN_X (16)
        lda     player_x+1
        bmi     @clamp_min
        bne     @left_done
        lda     player_x
        cmp     #TANK_MIN_X
        bcs     @left_done
@clamp_min:
        lda     #TANK_MIN_X
        sta     player_x
        stz     player_x+1
@left_done:
        rts

player_move_right:
        clc
        lda     player_x
        adc     #TANK_SPEED
        sta     player_x
        bcc     :+
        inc     player_x+1
:
        ; Clamp position to TANK_MAX_X (288)
        lda     player_x+1
        beq     @right_done
        cmp     #>TANK_MAX_X
        bcc     @right_done
        bne     @clamp_max
        lda     player_x
        cmp     #<TANK_MAX_X
        bcc     @right_done
@clamp_max:
        lda     #<TANK_MAX_X
        sta     player_x
        lda     #>TANK_MAX_X
        sta     player_x+1
@right_done:
        rts

player_kill:
        stz     player_alive
        lda     player_lives
        beq     :+
        dec     player_lives
:
        lda     #70
        sta     player_die_timer
        jsr     sfx_play_tank_explosion
        jsr     update_player_sprite
        jsr     hud_update_lives
        rts
