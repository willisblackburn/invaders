; ==============================================================================
; src/game.s - Master Game Loop & State Machine Transitions
; ==============================================================================

.include "ufo.s"

.export game_boot, game_main_loop, game_start_new, game_start_playing, game_next_wave
.export _game_start_playing = game_start_playing

game_boot:
        jsr     graphics_init
        jsr     sound_init
        jsr     shields_init
        jsr     highscore_load
        jsr     game_start_new
.ifndef __TEST__
        jsr     title_screen_init
.endif
        stz     game_state

game_main_loop:
        ; 1. Wait for VBLANK synchronization via VCGA frame counter
        lda     #BANK_VCGA
        sta     BANK_SELECT_D
        lda     VCGA_FRAME_CNT
@vblank_wait:
        cmp     VCGA_FRAME_CNT
        beq     @vblank_wait

        inc     game_frame_cnt
        bne     :+
        inc     game_frame_cnt+1
:
        ; 2. Synchronous 60 Hz audio & starfield twinkle updates
        jsr     sound_tick
        jsr     graphics_update_starfield

        ; 3. State Dispatch
        lda     game_state
        bne     @check_in_game

        ; ----------------------------------------------------------------------
        ; State 0: Title / High-Score Screen
        ; ----------------------------------------------------------------------
        jsr     title_screen_update
        jmp     game_main_loop

@check_in_game:
        cmp     #1
        beq     :+
        jmp     @check_initials
:

        ; ----------------------------------------------------------------------
        ; State 1: Active Gameplay
        ; ----------------------------------------------------------------------
        ; Poll ESC key (Key 1 -> $D086 bit 1) to return to Title
        lda     #BANK_KEYBOARD
        sta     BANK_SELECT_D
        lda     $D086
        and     #$02
        beq     @no_esc_game

        ; Return to Title Screen
        stz     game_state
        jsr     sfx_stop_ufo
        stz     ufo_active
        jsr     update_ufo_sprite
        jsr     title_screen_init
        lda     #BANK_VCGA
        sta     BANK_SELECT_D
        jmp     game_main_loop

@no_esc_game:
        lda     #BANK_VCGA
        sta     BANK_SELECT_D

        ; Update gameplay subsystems
        jsr     player_read_controls
        jsr     invaders_step_one
        jsr     missiles_update
        jsr     ufo_update
        jsr     collisions_check_all

        ; Check if all 55 invaders cleared: advance to next wave once explosion finishes
        lda     invaders_alive_cnt
        bne     @check_altitude
.ifndef __TEST__
        lda     invader_exp_timer
        bne     @check_altitude
.endif
        jsr     game_next_wave
        jmp     game_main_loop

@check_altitude:
        ; Check if formation invaded tank level (Game Over) or shields level
        jsr     invaders_check_low
        cmp     #2
        beq     @infiltration_game_over
        cmp     #1
        bne     @check_player_status

        ; Infiltrated shields level: erode bunker pixels under living invaders
        jsr     shield_erode_low_invaders
        jmp     @check_player_status

@infiltration_game_over:
        jsr     sfx_play_tank_explosion
        jmp     @trigger_game_over

@check_player_status:
        lda     player_alive
        bne     @continue_game

        ; Player destroyed: check explosion timer
        lda     player_die_timer
        bne     @continue_game

        ; Explosion finished: check remaining lives
        lda     player_lives
        beq     @trigger_game_over

        ; Respawn player tank
        jsr     player_init
.ifndef __TEST__
        jsr     hud_redraw_gameplay
.endif
        jmp     game_main_loop

@trigger_game_over:
        jsr     sfx_stop_ufo
        stz     ufo_active
        jsr     update_ufo_sprite

        ; Check if score qualifies for high score table
        jsr     highscore_check
        bcc     @not_high_score

        ; Qualifies for top 10! Transition to State 2 (Initials Entry)
        sta     hiscore_rank
        lda     #2
        sta     game_state
        jsr     initials_screen_init
        jmp     game_main_loop

@not_high_score:
        ; Does not qualify: Transition to State 3 (Game Over)
        lda     #$FF
        sta     hiscore_rank
        lda     #3
        sta     game_state
        jsr     game_over_init
        jmp     game_main_loop

@continue_game:
        jmp     game_main_loop

@check_initials:
        cmp     #2
        bne     @check_game_over

        ; ----------------------------------------------------------------------
        ; State 2: Enter Initials
        ; ----------------------------------------------------------------------
        jsr     initials_screen_update
        jmp     game_main_loop

@check_game_over:
        ; ----------------------------------------------------------------------
        ; State 3: Game Over Delay / Prompt
        ; ----------------------------------------------------------------------
        jsr     game_over_update
        jmp     game_main_loop

; ==============================================================================
; game_start_new
; Initialize state for a new game session
; ==============================================================================
game_start_new:
        stz     game_state
        stz     current_wave
        lda     #INITIAL_LIVES
        sta     player_lives
        stz     player_score
        stz     player_score+1
        stz     bonus_life_awarded

        lda     #36
        sta     invader_origin_y
        stz     invader_origin_y+1

        jsr     shields_init
.ifndef __TEST__
        jsr     graphics_init_invaders
.endif

        jsr     player_init
        jsr     invaders_init
        jsr     missiles_init
        jsr     ufo_init
        jsr     hud_update_lives
        rts

; ==============================================================================
; game_start_playing
; Transition from Title to Active Gameplay
; ==============================================================================
game_start_playing:
        jsr     game_start_new
        lda     #1
        sta     game_state

.ifndef __TEST__
        ; Show gameplay bitmap layers (Layer 1 Shields & Layer 2 Invaders)
        jsr     graphics_show_gameplay
        jsr     update_player_sprite

        ; Clear title screen rows 2..23
        lda     #2
        ldx     #23
        jsr     clear_l0_rows

        ; Redraw gameplay HUD
        jsr     hud_redraw_gameplay
.endif
        rts

; ==============================================================================
; game_next_wave
; Advance to the next wave after clearing all 55 invaders
; ==============================================================================
game_next_wave:
        inc     current_wave
        lda     current_wave
        cmp     #MAX_WAVE_DROPS         ; 5
        bcc     :+
        stz     current_wave            ; Wrap after 5 waves
:
        jsr     invaders_init

        ; Formation starts 8px lower per wave
        lda     current_wave
        asl
        asl
        asl                             ; current_wave * 8
        clc
        adc     #36
        sta     invader_origin_y
        stz     invader_origin_y+1

.ifndef __TEST__
        jsr     graphics_init_invaders
.endif
        jsr     shields_init
        jsr     missiles_init
        rts
