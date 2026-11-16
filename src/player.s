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

; Read Player Controls via Platform HAL
player_read_controls:
        lda     player_alive
        bne     @alive

        ; Tank is exploding: update countdown
        lda     player_die_timer
        beq     :+
        dec     player_die_timer
:       rts

@alive:
        jsr     hal_read_input
        pha

        ; 1. Check Left
        and     #INPUT_LEFT
        beq     :+
        jsr     player_move_left
:
        ; 2. Check Right
        pla
        pha
        and     #INPUT_RIGHT
        beq     :+
        jsr     player_move_right
:
        ; 3. Check Fire
        pla
        and     #INPUT_FIRE
        beq     :+
        jsr     player_missile_fire
:
        ; Update Player Tank Sprite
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

        ; Clear all active player and invader missiles
        jsr     missiles_init

        ; Cancel any active burst before hiding UFO/Tank sprites
        stz     exp_active

        ; Despawn and silence any active UFO and mystery score popup
        stz     ufo_active
        jsr     sfx_stop_ufo
        jsr     ufo_clear_popup
        jsr     update_ufo_sprite

        ; Hide intact tank sprite, then spawn 4-sprite tank explosion burst
        jsr     update_player_sprite
        jsr     explosions_spawn_tank
        jsr     sfx_play_tank_explosion
        jsr     hud_update_lives
        rts
