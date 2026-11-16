; ==============================================================================
; src/missiles.s - Player Laser & Invader Missiles Subsystem
; ==============================================================================

.export missiles_init, player_missile_fire, missiles_update
.export player_missile_remove, invader_missile_remove

; Precalculated column offsets for row * 11 (rows 0..4)
row_mul11_table:
        .byte   0, 11, 22, 33, 44

missiles_init:
        stz     p_missile_active
        stz     p_missile_cooldown
        stz     im_active+0
        stz     im_active+1
        stz     im_active+2
        lda     #40
        jsr     set_shot_reload_timer

        jsr     update_missile_sprites
        rts

; Trigger player laser launch
player_missile_fire:
        lda     player_alive
        beq     @skip_fire

        lda     p_missile_active
        bne     @skip_fire

        lda     p_missile_cooldown
        bne     @skip_fire

        ; Activate missile
        lda     #1
        sta     p_missile_active

        ; Position centered on 16px player tank (X + 7, Y - 4)
        clc
        lda     player_x
        adc     #7
        sta     p_missile_x
        lda     player_x+1
        adc     #0
        sta     p_missile_x+1

        sec
        lda     player_y
        sbc     #4
        sta     p_missile_y
        lda     player_y+1
        sbc     #0
        sta     p_missile_y+1

        lda     #TILE_PLAYER_MISSILE
        sta     p_missile_tile

        lda     #15                     ; Cooldown lockout
        sta     p_missile_cooldown

        jsr     sfx_play_laser
        jsr     update_missile_sprites

@skip_fire:
        rts

; 60 Hz Frame Update for all Missiles
missiles_update:
        ; ----------------------------------------------------------------------
        ; 1. Update Player Missile
        ; ----------------------------------------------------------------------
        lda     p_missile_active
        beq     @check_cooldown

        ; Move upward by MISSILE_PLAYER_SPD (4 pixels)
        sec
        lda     p_missile_y
        sbc     #MISSILE_PLAYER_SPD
        sta     p_missile_y
        bcs     :+
        dec     p_missile_y+1
:
        ; Check upper boundary (Y <= 12)
        lda     p_missile_y+1
        bne     @despawn_p
        lda     p_missile_y
        cmp     #12
        bcs     @check_cooldown
@despawn_p:
        stz     p_missile_active

@check_cooldown:
        lda     p_missile_cooldown
        beq     @update_alien_missiles
        dec     p_missile_cooldown

        ; ----------------------------------------------------------------------
        ; 2. Update Invader Missiles
        ; ----------------------------------------------------------------------
@update_alien_missiles:
        ldx     #0
@im_move_loop:
        lda     im_active, x
        beq     @next_im_move

        txa
        asl
        tay                             ; Word offset in im_x / im_y

        ; Move downward by MISSILE_INV_SPD (2 pixels)
        clc
        lda     im_y, y
        adc     #MISSILE_INV_SPD
        sta     im_y, y
        bcc     :+
        lda     im_y+1, y
        inc     A
        sta     im_y+1, y
:
        ; Cycle 4-frame animation (0..3)
        lda     im_anim_frame, x
        inc
        and     #$03
        sta     im_anim_frame, x

        ; Check bottom boundary (Y >= 196)
        lda     im_y+1, y
        bne     :+
        lda     im_y, y
        cmp     #196
        bcc     @next_im_move
:
        stz     im_active, x

@next_im_move:
        inx
        cpx     #MAX_INV_MISSILES
        bne     @im_move_loop

        ; ----------------------------------------------------------------------
        ; 3. Invader Bomb Reload & Spawn Check
        ; ----------------------------------------------------------------------
        lda     invaders_alive_cnt
        beq     @update_sprites

        lda     im_reload_timer
        beq     @try_spawn_bomb
        dec     im_reload_timer
        jmp     @update_sprites

@try_spawn_bomb:
        ; Find free slot in im_active (0..MAX_INV_MISSILES-1)
        ldx     #0
@find_slot:
        lda     im_active, x
        beq     @found_free_slot
        inx
        cpx     #MAX_INV_MISSILES
        bne     @find_slot
        ; No free missile slot
        lda     #30
        jsr     set_shot_reload_timer
        jmp     @update_sprites

@found_free_slot:
        ; X = free missile slot (0..2)
        ; Pick random column 0..10 based on frame counter (modulo 11)
        lda     game_frame_cnt
:       sec
        sbc     #11
        bcs     :-
        adc     #11
        sta     tmp1                    ; Column index (0..10)

        ; Scan from bottom row (4) up to row (0) for alive invader in this column
        ldy     #4
@row_scan:
        phy
        lda     row_mul11_table, y
        clc
        adc     tmp1                    ; Invader index = row * 11 + col
        tay
        lda     invader_alive_grid, y
        beq     @row_miss

        ; Found alive invader at index Y!
        pla                             ; Discard saved row counter, leaving genuine invader index in Y
        ; Initialize missile slot in X
        lda     #1
        sta     im_active, x
        txa
        sta     im_type, x              ; Slot 0=rolling, 1=plunger, 2=squiggly
        stz     im_anim_frame, x

        txa
        asl
        tax                             ; Coordinate word index

        ; X position: invader_pos_x[Y] + 5
        clc
        lda     invader_pos_x, y
        adc     #5
        sta     im_x, x
        lda     invader_pos_x_hi, y
        adc     #0
        sta     im_x+1, x

        ; Y position: invader_pos_y[Y] + 8
        clc
        lda     invader_pos_y, y
        adc     #8
        sta     im_y, x
        stz     im_y+1, x

        ; Reset reload timer based on alive count and post-clamp firing tier
        lda     invaders_alive_cnt
        asl                             ; Scale tempo
        cmp     #30
        bcs     :+
        lda     #30
:       jsr     set_shot_reload_timer
        jmp     @update_sprites

@row_miss:
        ply
        dey
        bpl     @row_scan

        ; No alive invader in this column: retry soon (scaled by firing tier)
        jsr     set_retry_reload_timer

        ; ----------------------------------------------------------------------
        ; 4. Update Hardware Sprite Registers
        ; ----------------------------------------------------------------------
@update_sprites:
        jsr     update_missile_sprites
        rts

; Compute post-clamp firing tier: clamp(current_wave - MAX_WAVE_DROPS, 0, MAX_FIRE_RATE_TIERS)
calc_fire_tier:
        lda     current_wave
        sec
        sbc     #MAX_WAVE_DROPS
        bcs     @above_clamp
        lda     #0
        rts
@above_clamp:
        cmp     #MAX_FIRE_RATE_TIERS
        bcc     @tier_ready
        lda     #MAX_FIRE_RATE_TIERS
@tier_ready:
        rts

; Subtract (fire_tier * 8) from base reload in A, saturating at 0, into im_reload_timer
set_shot_reload_timer:
        sta     scratch_byte
        jsr     calc_fire_tier
        asl
        asl
        asl                             ; fire_tier * FIRE_TIER_SHOT_STEP (0..112)
        sta     tmp2
        lda     scratch_byte
        sec
        sbc     tmp2
        bcs     @store_shot_reload
        lda     #0
@store_shot_reload:
        sta     im_reload_timer
        rts

; Subtract (fire_tier * 2) from empty-column retry (15), saturating at 0, into im_reload_timer
set_retry_reload_timer:
        jsr     calc_fire_tier
        asl                             ; fire_tier * FIRE_TIER_RETRY_STEP (0..28)
        sta     tmp2
        lda     #15
        sec
        sbc     tmp2
        bcs     @store_retry_reload
        lda     #0
@store_retry_reload:
        sta     im_reload_timer
        rts

player_missile_remove:
        stz     p_missile_active
        jsr     update_missile_sprites
        rts

invader_missile_remove:
        stz     im_active, x
        jsr     update_missile_sprites
        rts
