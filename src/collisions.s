; ==============================================================================
; src/collisions.s - Comprehensive Hitbox & Pixel Collision Dispatch
; ==============================================================================

.export collisions_check_all
.export collision_player_missile_vs_shields
.export collision_player_missile_vs_invaders
.export collision_player_missile_vs_ufo
.export collision_invader_missiles_vs_shields
.export collision_invader_missiles_vs_player
.export collision_missile_vs_missile

; Mystery UFO Score Table (50, 100, 150, 300)
ufo_score_lut:
        .word   50, 100, 150, 300

; ==============================================================================
; Master Collision Dispatch Loop
; ==============================================================================
collisions_check_all:
        jsr     collision_player_missile_vs_ufo
        jsr     collision_player_missile_vs_invaders
        jsr     collision_missile_vs_missile
        jsr     collision_player_missile_vs_shields
        jsr     collision_invader_missiles_vs_shields
        jsr     collision_invader_missiles_vs_player
        rts

; ==============================================================================
; 1. Player Missile vs Invaders (Hitbox 12x8)
; ==============================================================================
collision_player_missile_vs_invaders:
        lda     p_missile_active
        bne     :+
        rts
:
        ldx     #0                      ; Invader index (0..54)

@invader_loop:
        lda     invader_alive_grid, x
        beq     @next_invader

        ; Horizontal check: (p_missile_x + 1 >= invader_pos_x) && (p_missile_x < invader_pos_x + 12)
        ; Equivalent to: 0 <= (p_missile_x + 1) - invader_pos_x < 13
        clc
        lda     p_missile_x
        adc     #1
        sta     tmp1
        lda     p_missile_x+1
        adc     #0
        sta     tmp1+1

        sec
        lda     tmp1
        sbc     invader_pos_x, x
        sta     tmp1
        lda     tmp1+1
        sbc     invader_pos_x_hi, x
        bne     @next_invader
        lda     tmp1
        cmp     #13
        bcs     @next_invader

        ; Vertical check: p_missile_y in [invader_pos_y, invader_pos_y + 8)
        lda     p_missile_y+1
        bne     @next_invader
        lda     p_missile_y
        cmp     invader_pos_y, x
        bcc     @next_invader
        sec
        sbc     invader_pos_y, x
        cmp     #9                      ; Height tolerance (0..8)
        bcs     @next_invader

        ; --- Hit Confirmed ---
        stz     p_missile_active

        ; Kill invader at index X
        txa
        pha                             ; Save invader index
        jsr     invaders_kill
        pla                             ; Restore invader index
        tax

        ; Award points based on row
        ; Row 0 (0..10): 30 pts; Rows 1-2 (11..32): 20 pts; Rows 3-4 (33..54): 10 pts
        cpx     #11
        bcs     @check_crab
        lda     #SCORE_SQUID            ; 30 pts
        jmp     @add_score
@check_crab:
        cpx     #33
        bcs     @is_octo
        lda     #SCORE_CRAB             ; 20 pts
        jmp     @add_score
@is_octo:
        lda     #SCORE_OCTOPUS          ; 10 pts

@add_score:
        clc
        adc     player_score
        sta     player_score
        bcc     :+
        inc     player_score+1
:
        ; Check 1,500 bonus tank threshold and refresh HUD score immediately
        jsr     check_bonus_life
        jsr     hud_update_score
        rts

@next_invader:
        inx
        cpx     #INVADERS_TOTAL
        bne     @invader_loop
        rts

; ==============================================================================
; 2. Player Missile vs Mystery UFO (Hitbox 16x10 at top)
; ==============================================================================
collision_player_missile_vs_ufo:
        lda     p_missile_active
        beq     @no_hit
        lda     ufo_active
        beq     @no_hit

        ; Horizontal check: (p_missile_x + 1 >= ufo_x) && (p_missile_x < ufo_x + 16)
        ; Equivalent to: 0 <= (p_missile_x + 1) - ufo_x < 17
        clc
        lda     p_missile_x
        adc     #1
        sta     tmp1
        lda     p_missile_x+1
        adc     #0
        sta     tmp1+1

        sec
        lda     tmp1
        sbc     ufo_x
        sta     tmp1
        lda     tmp1+1
        sbc     ufo_x+1
        bne     @no_hit
        lda     tmp1
        cmp     #17
        bcs     @no_hit

        ; Vertical check: p_missile_y in [ufo_y, ufo_y + 10)
        sec
        lda     p_missile_y
        sbc     ufo_y
        sta     tmp1
        lda     p_missile_y+1
        sbc     ufo_y+1
        bne     @no_hit
        lda     tmp1
        cmp     #10
        bcs     @no_hit

        ; --- UFO Hit Confirmed ---
        stz     p_missile_active
        stz     ufo_active
        jsr     sfx_stop_ufo

        ; Reset UFO spawn timer to avoid 16-bit underflow (15 seconds / 900 frames)
        lda     #<900
        sta     ufo_timer
        lda     #>900
        sta     ufo_timer+1

        ; Mystery points lookup: 50, 100, 150, or 300
        lda     game_frame_cnt
        and     #$03
        asl                             ; Word index
        tax
        lda     ufo_score_lut, x
        sta     tmp1
        lda     ufo_score_lut+1, x
        sta     tmp1+1

        clc
        lda     player_score
        adc     tmp1
        sta     player_score
        lda     player_score+1
        adc     tmp1+1
        sta     player_score+1

        lda     tmp1
        sta     ufo_last_score
        lda     #60
        sta     ufo_score_timer

        jsr     check_bonus_life
        jsr     hud_update_score
        jsr     sfx_play_invader_explosion
        jsr     update_ufo_sprite

@no_hit:
        rts

; ==============================================================================
; 3. Player Missile vs Shields (2bpp Bitmap Detection & Upward Crater)
; ==============================================================================
collision_player_missile_vs_shields:
        lda     p_missile_active
        beq     @shield_miss

        lda     p_missile_y+1
        bne     @shield_miss
        lda     p_missile_y
        cmp     #SHIELD_TOP_Y
        bcc     @shield_miss
        cmp     #(SHIELD_BOTTOM_Y + 1)
        bcs     @shield_miss

        ; Test pixel collision in Layer 1 VRAM
        lda     p_missile_x
        sta     shield_px_x
        lda     p_missile_x+1
        sta     shield_px_x+1
        lda     p_missile_y
        sta     shield_px_y
        lda     p_missile_y+1
        sta     shield_px_y+1

        jsr     shield_check_collision
        bcc     @shield_miss

        ; Hit! Carve upward crater and consume player missile
        stz     p_missile_active
        stz     crater_type             ; 0 = upward crater
        jsr     shield_erode_crater

@shield_miss:
        rts

; ==============================================================================
; 4. Invader Missiles vs Shields (2bpp Bitmap Detection & Downward Crater)
; ==============================================================================
collision_invader_missiles_vs_shields:
        ldx     #0                      ; Bomb slot (0..2)

@bomb_shield_loop:
        lda     im_active, x
        beq     @next_bomb_shield

        txa
        asl
        tay                             ; Word offset for coordinates

        lda     im_y+1, y
        bne     @next_bomb_shield
        lda     im_y, y
        cmp     #SHIELD_TOP_Y
        bcc     @next_bomb_shield
        cmp     #(SHIELD_BOTTOM_Y + 1)
        bcs     @next_bomb_shield

        ; Check solid pixel
        lda     im_x, y
        sta     shield_px_x
        lda     im_x+1, y
        sta     shield_px_x+1
        lda     im_y, y
        sta     shield_px_y
        lda     im_y+1, y
        sta     shield_px_y+1

        phx
        jsr     shield_check_collision
        plx
        bcc     @next_bomb_shield

        ; Hit! Carve downward crater and consume alien bomb
        stz     im_active, x
        lda     #1
        sta     crater_type             ; 1 = downward crater
        phx
        jsr     shield_erode_crater
        plx

@next_bomb_shield:
        inx
        cpx     #3
        bne     @bomb_shield_loop
        rts

; ==============================================================================
; 5. Invader Missiles vs Player Tank (Hitbox 16x10 at bottom)
; ==============================================================================
collision_invader_missiles_vs_player:
        lda     player_alive
        beq     @tank_hit_done

        ldx     #0                      ; Bomb slot (0..2)

@bomb_tank_loop:
        lda     im_active, x
        beq     @next_bomb_tank

        txa
        asl
        tay                             ; Coordinate word index

        ; Horizontal check: (im_x + 1 >= player_x) && (im_x < player_x + 16)
        ; Equivalent to: 0 <= (im_x + 1) - player_x < 17
        clc
        lda     im_x, y
        adc     #1
        sta     tmp1
        lda     im_x+1, y
        adc     #0
        sta     tmp1+1

        sec
        lda     tmp1
        sbc     player_x
        sta     tmp1
        lda     tmp1+1
        sbc     player_x+1
        bne     @next_bomb_tank
        lda     tmp1
        cmp     #17
        bcs     @next_bomb_tank

        ; Vertical check: im_y in [player_y, player_y + 10)
        sec
        lda     im_y, y
        sbc     player_y
        sta     tmp1
        lda     im_y+1, y
        sbc     player_y+1
        bne     @next_bomb_tank
        lda     tmp1
        cmp     #10
        bcs     @next_bomb_tank

        ; --- Direct Hit on Player Tank ---
        stz     im_active, x
        stz     player_alive
        lda     player_lives
        beq     :+
        dec     player_lives
:
        lda     #70
        sta     player_die_timer
        jsr     sfx_play_tank_explosion
        jsr     update_player_sprite
        rts

@next_bomb_tank:
        inx
        cpx     #3
        bne     @bomb_tank_loop

@tank_hit_done:
        rts

; ==============================================================================
; 6. Mid-Air Missile vs Missile Collision (|dx| <= 4 && |dy| <= 4)
; ==============================================================================
collision_missile_vs_missile:
        lda     p_missile_active
        beq     @mm_done

        ldx     #0

@mm_loop:
        lda     im_active, x
        beq     @next_mm

        txa
        asl
        tay

        ; Horizontal check: (p_missile_x + 1 >= im_x) && (p_missile_x <= im_x + 1)
        ; Equivalent to: 0 <= (p_missile_x + 1) - im_x[y] < 3
        clc
        lda     p_missile_x
        adc     #1
        sta     tmp1
        lda     p_missile_x+1
        adc     #0
        sta     tmp1+1

        sec
        lda     tmp1
        sbc     im_x, y
        sta     tmp1
        lda     tmp1+1
        sbc     im_x+1, y
        bne     @next_mm
        lda     tmp1
        cmp     #3
        bcs     @next_mm

        ; |p_missile_y - im_y[x]| <= 4
        sec
        lda     p_missile_y
        sbc     im_y, y
        sta     tmp1
        lda     p_missile_y+1
        sbc     im_y+1, y
        beq     @diff_y_ok
        cmp     #$FF
        bne     @next_mm
        lda     #0
        sec
        sbc     tmp1
        sta     tmp1
@diff_y_ok:
        lda     tmp1
        cmp     #5
        bcs     @next_mm

        ; Mid-air destruction!
        stz     p_missile_active
        stz     im_active, x
        jsr     sfx_play_invader_explosion
        rts

@next_mm:
        inx
        cpx     #3
        bne     @mm_loop

@mm_done:
        rts

; ==============================================================================
; Helper: Check and Award 1,500-Point Bonus Life
; ==============================================================================
check_bonus_life:
        lda     bonus_life_awarded
        bne     @skip_bonus
        lda     player_score+1
        cmp     #>BONUS_LIFE_SCORE
        bcc     @skip_bonus
        bne     @grant_bonus
        lda     player_score
        cmp     #<BONUS_LIFE_SCORE
        bcc     @skip_bonus
@grant_bonus:
        inc     player_lives
        lda     #1
        sta     bonus_life_awarded
        jsr     hud_update_lives
@skip_bonus:
        rts
