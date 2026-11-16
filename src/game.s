; ==============================================================================
; src/game.s - Master Game Loop & State Machine Transitions
; ==============================================================================

.include "ufo.s"

.export game_boot, game_main_loop, game_step_playing, game_start_new, game_start_playing, game_next_wave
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
        ; 1. Wait for VBLANK synchronization via platform HAL
        jsr     hal_wait_vblank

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
        jsr     game_step_playing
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
; game_step_playing
; Advance one 60 Hz frame of State 1 (Active Gameplay)
; ==============================================================================
game_step_playing:
        ; Poll ESC key via platform HAL to return to Title Screen
        jsr     hal_read_input
        and     #INPUT_ESC
        beq     @check_level_intro

        stz     game_state
        stz     level_intro_timer
        jsr     level_banner_clear
        jsr     sfx_stop_ufo
        stz     ufo_active
        jsr     ufo_clear_popup
        jsr     explosions_init
        jsr     update_ufo_sprite
        jsr     title_screen_init
        rts

@check_level_intro:
        ; Hold starting configuration while "LEVEL {n}" intro banner counts down
        lda     level_intro_timer
        beq     @gameplay_active
        dec     level_intro_timer
        bne     @intro_hold
        jsr     level_banner_clear
@intro_hold:
        rts

@gameplay_active:
        jsr     player_read_controls
        lda     player_alive
        bne     @active_play_step

        ; Tank is exploding: freeze invaders, missiles, and UFO; advance burst only
        jsr     explosions_update
        jmp     @check_player_status

@active_play_step:
        jsr     invaders_step_one
        jsr     missiles_update
        jsr     ufo_update
        jsr     explosions_update
        jsr     collisions_check_all

        ; If tank was destroyed on this frame, skip wave/altitude checks
        lda     player_alive
        beq     @check_player_status

        ; Check if all 55 invaders cleared: advance to next wave once explosion finishes
        lda     invaders_alive_cnt
        bne     @check_altitude
.ifndef __TEST__
        lda     invader_exp_timer
        bne     @check_altitude
.endif
        jsr     game_next_wave
        rts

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
        stz     player_lives
        jsr     player_kill
        rts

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
        rts

@trigger_game_over:
        jsr     sfx_stop_ufo
        stz     ufo_active
        jsr     ufo_clear_popup
        jsr     explosions_init
        jsr     update_ufo_sprite

        ; Check if score qualifies for high score table
        jsr     highscore_check
        bcc     @not_high_score

        ; Qualifies for top 10! Transition to State 2 (Initials Entry)
        sta     hiscore_rank
        lda     #2
        sta     game_state
.ifndef __TEST__
        jsr     initials_screen_init
.endif
        rts

@not_high_score:
        ; Does not qualify: Transition to State 3 (Game Over)
        lda     #$FF
        sta     hiscore_rank
        lda     #3
        sta     game_state
.ifndef __TEST__
        jsr     game_over_init
.endif
@continue_game:
        rts

; ==============================================================================
; game_start_new
; Initialize state for a new game session
; ==============================================================================
game_start_new:
        stz     game_state
        stz     current_wave
        stz     level_intro_timer
        lda     #1
        sta     current_level
        stz     current_level+1
        lda     #INITIAL_LIVES
        sta     player_lives
        stz     player_score
        stz     player_score+1
        stz     bonus_life_awarded

        lda     #INVADER_START_Y
        sta     invader_origin_y
        stz     invader_origin_y+1

        jsr     shields_init
        jsr     invaders_init
        jsr     graphics_init_invaders
        jsr     player_init
        jsr     missiles_init
        jsr     explosions_init
        jsr     ufo_init
        jsr     ufo_clear_popup
        stz     str_level_banner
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
        ; Clear title screen rows 2..23 before showing gameplay layers
        lda     #2
        ldx     #23
        jsr     clear_l0_rows

        ; Show gameplay bitmap/tile layers (Layer 1 Shields & Layer 2 Invaders)
        jsr     graphics_show_gameplay
        jsr     update_player_sprite

        ; Redraw gameplay HUD
        jsr     hud_redraw_gameplay
.endif
        lda     #LEVEL_INTRO_FRAMES
        sta     level_intro_timer
        jsr     level_banner_show
        rts

; ==============================================================================
; game_next_wave
; Advance to the next wave after clearing all 55 invaders
; ==============================================================================
game_next_wave:
        ; Saturating 16-bit increment of 1-based current_level (up to $FFFF)
        inc     current_level
        bne     @level_inc_done
        inc     current_level+1
        bne     @level_inc_done
        lda     #$FF
        sta     current_level
        sta     current_level+1
@level_inc_done:

        ; Saturating 8-bit increment of 0-based current_wave (up to $FF)
        lda     current_wave
        cmp     #$FF
        beq     @wave_inc_done
        inc     current_wave
@wave_inc_done:

        ; Formation starts 8px lower per wave, clamped at MAX_WAVE_DROPS (5 -> Y = 76)
        lda     current_wave
        cmp     #MAX_WAVE_DROPS
        bcc     @calc_drop
        lda     #MAX_WAVE_DROPS
@calc_drop:
        asl
        asl
        asl                             ; min(current_wave, 5) * 8
        clc
        adc     #INVADER_START_Y
        sta     invader_origin_y
        stz     invader_origin_y+1

        jsr     shields_init
        jsr     invaders_init
        jsr     graphics_init_invaders
        jsr     player_init
        jsr     missiles_init
        jsr     explosions_init
        jsr     ufo_init
        jsr     ufo_clear_popup
        jsr     hud_update_lives
        jsr     hud_update_score
        lda     #LEVEL_INTRO_FRAMES
        sta     level_intro_timer
        jsr     level_banner_show
        rts
