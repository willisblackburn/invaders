; ==============================================================================
; src/game.s - Master Game Loop & State Machine Transitions
; ==============================================================================

.include "ufo.s"

.export game_boot, game_main_loop, game_step_playing, game_start_new, game_start_playing, game_next_wave
.export game_sync_active_score, game_swap_players, game_hiscore_continue
.export _game_start_playing = game_start_playing

game_boot:
        jsr     graphics_init
        jsr     sound_init
        jsr     shields_init
        jsr     highscore_load
        lda     #1
        sta     num_players
        stz     active_player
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
        stz     active_player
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

        ; Explosion finished: in 2-player mode, switch to opponent if they have lives
        lda     num_players
        cmp     #2
        bne     @single_player_respawn

        lda     p_saved_player_lives
        beq     @single_player_respawn

        jsr     game_swap_players
        rts

@single_player_respawn:
        ; Check remaining lives of current player
        lda     player_lives
        beq     @trigger_game_over

        ; Respawn player tank
        jsr     player_init
.ifndef __TEST__
        jsr     hud_redraw_gameplay
.endif
        rts

@trigger_game_over:
        jsr     game_sync_active_score
        jsr     sfx_stop_ufo
        stz     ufo_active
        jsr     ufo_clear_popup
        jsr     explosions_init
        jsr     update_ufo_sprite

        ; Check if any player's score qualifies for high score table (starting at P1)
        stz     hiscore_player_idx
@check_hiscore_loop:
        jsr     game_load_hiscore_candidate
        jsr     highscore_check
        bcs     game_enter_initials

        inc     hiscore_player_idx
        lda     hiscore_player_idx
        cmp     num_players
        bcc     @check_hiscore_loop

        ; Neither player qualified: Transition to State 3 (Game Over)
        stz     active_player
        lda     #$FF
        sta     hiscore_rank
        lda     #3
        sta     game_state
.ifndef __TEST__
        jsr     game_over_init
.endif
@continue_game:
        rts

game_enter_initials:
        ; Qualifies for top 10! Transition to State 2 (Initials Entry)
        sta     hiscore_rank
        lda     hiscore_player_idx
        sta     active_player
        lda     #2
        sta     game_state
.ifndef __TEST__
        jsr     initials_screen_init
.endif
        rts

; Called from title.s after committing one player's initials to check next player
game_hiscore_continue:
        inc     hiscore_player_idx
@continue_loop:
        lda     hiscore_player_idx
        cmp     num_players
        bcs     @all_hiscores_done
        jsr     game_load_hiscore_candidate
        jsr     highscore_check
        bcs     game_enter_initials
        inc     hiscore_player_idx
        bra     @continue_loop

@all_hiscores_done:
        stz     active_player
        stz     game_state
.ifndef __TEST__
        jsr     title_screen_init
.endif
        rts

; Helper: copy p1_score or p2_score (selected by hiscore_player_idx) into player_score
game_load_hiscore_candidate:
        lda     hiscore_player_idx
        bne     @load_p2_score
        lda     p1_score
        sta     player_score
        lda     p1_score+1
        sta     player_score+1
        rts
@load_p2_score:
        lda     p2_score
        sta     player_score
        lda     p2_score+1
        sta     player_score+1
        rts

; ==============================================================================
; game_start_new
; Initialize state for a new game session
; ==============================================================================
game_start_new:
        ; Ensure num_players defaults to 1 when called directly by unit tests
        lda     num_players
        cmp     #2
        beq     :+
        lda     #1
        sta     num_players
:
        stz     active_player
        stz     turn_banner_mode
        stz     player_level_started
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
        stz     p1_score
        stz     p1_score+1
        stz     p2_score
        stz     p2_score+1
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

        ; In 2-player mode, snapshot pristine Level 1 state for Player 2
        lda     num_players
        cmp     #2
        bne     @skip_p2_init
        jsr     @init_saved_p2_state
@skip_p2_init:
        jsr     hud_update_lives
        rts

; Copy pristine active Level 1 state into inactive-player snapshot for Player 2
@init_saved_p2_state:
        ldy     #0
@copy_p2_scalars:
        ldx     swap_zp_addrs, y
        lda     $00, x
        sta     p_saved_scalars, y
        iny
        cpy     #SWAP_SCALAR_COUNT
        bne     @copy_p2_scalars

        ldx     #0
@copy_p2_invaders:
        lda     invader_alive_grid, x
        sta     p_saved_invader_alive_grid, x
        inx
        cpx     #(INVADERS_TOTAL * 4)
        bne     @copy_p2_invaders

        jsr     shields_save_bunkers
        rts

; ==============================================================================
; game_start_playing
; Transition from Title to Active Gameplay
; ==============================================================================
game_start_playing:
        jsr     game_start_new
        lda     #1
        sta     game_state
        sta     player_level_started
        stz     turn_banner_mode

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
        stz     turn_banner_mode
        lda     #1
        sta     player_level_started
        lda     #LEVEL_INTRO_FRAMES
        sta     level_intro_timer
        jsr     level_banner_show
        rts

; ==============================================================================
; game_sync_active_score
; Mirror active player_score into p1_score or p2_score for dual-player HUD
; ==============================================================================
game_sync_active_score:
        lda     active_player
        bne     @sync_p2
        lda     player_score
        sta     p1_score
        lda     player_score+1
        sta     p1_score+1
        rts
@sync_p2:
        lda     player_score
        sta     p2_score
        lda     player_score+1
        sta     p2_score+1
        rts

; ==============================================================================
; game_swap_players
; Swap active player state with inactive-player BSS snapshot, re-render
; shields and invaders, reset transient entities, and show turn banner.
; ==============================================================================
game_swap_players:
        jsr     game_sync_active_score

        ; 1. Swap scalar ZP state with p_saved_scalars
        ldy     #0
@swap_scalars:
        ldx     swap_zp_addrs, y
        lda     $00, x
        pha
        lda     p_saved_scalars, y
        sta     $00, x
        pla
        sta     p_saved_scalars, y
        iny
        cpy     #SWAP_SCALAR_COUNT
        bne     @swap_scalars

        ; 2. Swap 4 x 55-byte invader formation arrays (220 contiguous bytes)
        ldx     #0
@swap_invaders:
        lda     invader_alive_grid, x
        tay
        lda     p_saved_invader_alive_grid, x
        sta     invader_alive_grid, x
        tya
        sta     p_saved_invader_alive_grid, x
        inx
        cpx     #(INVADERS_TOTAL * 4)
        bne     @swap_invaders

        ; 3. Swap 4 destructible bunker regions (384 bytes) and sync video hardware
        jsr     shields_swap_bunkers

        ; 4. Toggle active player (0 <-> 1) and clear transient invader explosion
        lda     active_player
        eor     #1
        sta     active_player
        stz     invader_exp_timer
        stz     invader_exp_idx

        ; 5. Re-render incoming player's living invaders and reset transient entities
        jsr     invaders_redraw_all
        jsr     player_init
        jsr     missiles_init
        jsr     explosions_init
        jsr     ufo_init
        jsr     ufo_clear_popup

        ; 6. Select banner format: "PLAYER {p} - LEVEL {n}" on first turn of level,
        ;    or "PLAYER {p}" when resuming an in-progress wave
        lda     player_level_started
        bne     @resume_banner
        stz     turn_banner_mode
        lda     #1
        sta     player_level_started
        bra     @show_turn_hud
@resume_banner:
        lda     #1
        sta     turn_banner_mode

@show_turn_hud:
.ifndef __TEST__
        jsr     hud_redraw_gameplay
.endif
        jsr     hud_update_lives
        lda     #LEVEL_INTRO_FRAMES
        sta     level_intro_timer
        jsr     level_banner_show
        rts

; Table of Zero-Page addresses swapped between active and inactive players.
; Order MUST match p_saved_scalars in src/state.inc.
swap_zp_addrs:
        .byte   <current_wave
        .byte   <current_level, <(current_level+1)
        .byte   <player_lives
        .byte   <player_score, <(player_score+1)
        .byte   <bonus_life_awarded
        .byte   <player_level_started
        .byte   <invaders_alive_cnt
        .byte   <invader_cursor
        .byte   <invader_dir
        .byte   <invader_edge_hit
        .byte   <invader_origin_x, <(invader_origin_x+1)
        .byte   <invader_origin_y, <(invader_origin_y+1)
        .byte   <invader_anim_frame
        .byte   <invader_min_x, <(invader_min_x+1)
        .byte   <invader_max_x, <(invader_max_x+1)
        .byte   <invader_drop_request
        .byte   <invader_step_timer
        .byte   <sound_march_tempo
        .byte   <sound_march_idx
SWAP_SCALAR_COUNT = * - swap_zp_addrs
