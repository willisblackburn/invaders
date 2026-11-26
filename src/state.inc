; ==============================================================================
; src/state.inc - Shared Zero-Page ($80-$F0) & BSS Game State Allocations
; ==============================================================================

.segment "ZEROPAGE"

.ifndef __TEST__
.export ptr1, key_debounce
ptr1:                   .res 2      ; Primary indirect pointer
.else
.importzp ptr1
.endif
ptr2:                   .res 2      ; Secondary indirect pointer
tmp1:                   .res 2      ; 16-bit temporary variable
tmp2:                   .res 2      ; 16-bit temporary variable
tmp_x:                  .res 1      ; Temporary coordinate X
tmp_y:                  .res 1      ; Temporary coordinate Y
loop_cnt:               .res 1      ; General loop counter
scratch_byte:           .res 1      ; General scratch byte

; --- Master Game State ($8C-$96) ---
game_state:             .res 1      ; 0=Title, 1=Play, 2=Initials, 3=Game Over
current_wave:           .res 1      ; Clamped/saturated 0-based wave index (0..255)
player_lives:           .res 1      ; Remaining player tanks (starts at 3)
player_score:           .res 2      ; 16-bit little-endian binary score
high_score:             .res 2      ; Current session top score
bonus_life_awarded:     .res 1      ; 1 if 1,500 bonus tank was granted, else 0
game_frame_cnt:         .res 2      ; 16-bit running game tick counter
vblank_flag:            .res 1      ; Flag set by VBLANK sync

; --- Player Tank State ($97-$9C) ---
player_x:               .res 2      ; 16-bit logical X coordinate (16..288)
player_y:               .res 2      ; 16-bit logical Y coordinate (184)
player_alive:           .res 1      ; 1=active, 0=destroyed
player_die_timer:       .res 1      ; Explosion countdown timer

; --- Player Missile State ($9D-$A3) ---
p_missile_active:       .res 1      ; 0=inactive, 1=in flight
p_missile_x:            .res 2      ; 16-bit logical X coordinate
p_missile_y:            .res 2      ; 16-bit logical Y coordinate
p_missile_tile:         .res 1      ; Sprite tile index
p_missile_cooldown:     .res 1      ; Firing lockout counter

; --- Invader Fleet Formation Engine ($A4-$B4) ---
invaders_alive_cnt:     .res 1      ; Count of living invaders (0..55)
invader_cursor:         .res 1      ; Stepping cursor (0..54)
invader_dir:            .res 1      ; 0 = right (+3px), 1 = left (-3px)
invader_edge_hit:       .res 1      ; Flag: 1 if boundary touched during current fleet scan
invader_origin_x:       .res 2      ; Top-left logical anchor X of formation
invader_origin_y:       .res 2      ; Top-left logical anchor Y of formation
invader_anim_frame:     .res 1      ; Animation frame toggle (0 or 1)
invader_min_x:          .res 2      ; Leftmost alive invader logical X
invader_max_x:          .res 2      ; Rightmost alive invader logical X
invader_drop_request:   .res 1      ; 1 = fleet must drop 8px on next fleet cycle
invader_step_timer:     .res 1      ; Frame delay timer between steps
invader_exp_timer:      .res 1      ; Invader explosion animation countdown (0..9)
invader_exp_idx:        .res 1      ; Index (0..54) of currently exploding invader

; --- Invader Missiles (Up to 3 concurrent) ($B5-$CA) ---
im_active:              .res 3      ; 3 bytes: 1 if active, 0 if free
im_x:                   .res 6      ; 3 x 16-bit logical X
im_y:                   .res 6      ; 3 x 16-bit logical Y
im_anim_frame:          .res 3      ; 3 bytes: cycling animation frame
im_type:                .res 3      ; 3 bytes: 0=rolling, 1=plunger, 2=squiggly
im_reload_timer:        .res 1      ; Countdown until next invader can drop bomb

; --- Mystery UFO State ($CB-$D5) ---
ufo_active:             .res 1      ; 0=inactive, 1=flying across top
ufo_x:                  .res 2      ; 16-bit logical X coordinate
ufo_y:                  .res 2      ; 16-bit logical Y coordinate (12)
ufo_dir:                .res 1      ; 0=left-to-right, 1=right-to-left
ufo_timer:              .res 2      ; 16-bit countdown until next UFO appearance
ufo_score_timer:        .res 1      ; Display timer for mystery score popup
ufo_score_idx:          .res 1      ; Mystery score index (0=50, 1=100, 2=150, 3=300)
ufo_last_score          = ufo_score_idx
ufo_score_col:          .res 1      ; Clamped Layer 0 column (1..36) for Row 2 popup

; --- Audio Engine State ($D6-$E0) ---
sound_march_tempo:      .res 1      ; Interval between march notes = max(4, alive)
sound_march_timer:      .res 1      ; March countdown timer
sound_march_idx:        .res 1      ; 0..3 note index in descending bass sequence
sfx_laser_timer:        .res 1      ; Laser SFX duration timer
sfx_explosion_timer:    .res 1      ; Explosion SFX duration timer
sfx_ufo_state:          .res 1      ; 0=off, 1=UFO warble active, 2=UFO crash spiral
sfx_ufo_timer:          .res 1      ; UFO crash spiral countdown timer
music_seq_ptr:          .res 2      ; Pointer to active byte in music score
music_seq_timer:        .res 1      ; Ticks until next music event
music_tempo_cnt:        .res 1      ; Music tempo prescaler

; --- Shield & Collision Scratch ($E1-$E7) ---
shield_px_x:            .res 2      ; Logical collision coordinate X (0..319)
shield_px_y:            .res 2      ; Logical collision coordinate Y (144..175)
crater_type:            .res 1      ; 0=player missile (upward), 1=alien bomb (downward)
hit_target_type:        .res 1      ; Collision result identifier
hit_target_id:          .res 1      ; Sub-target ID (invader index 0..54)

; --- High Score & UI Scratch ($E8-$ED) ---
hiscore_rank:           .res 1      ; Qualifying rank (0..9) or $FF
hiscore_char_idx:       .res 1      ; Active initial position (0..2)
hiscore_cursor_char:    .res 1      ; Current selected letter ('A'..'Z')
title_blink_timer:      .res 1      ; "PRESS SPACE" blink counter
key_debounce:           .res 2      ; Input debounce timers

; --- Level Progression & Pre-Level Intro State ($EE-$F0) ---
current_level:          .res 2      ; 16-bit 1-based level number (1..65535)
level_intro_timer:      .res 1      ; Pre-level "LEVEL {n}" countdown (0..90 frames)

; --- Two-Player Mode & Turn Control State ($F1-$F5) ---
num_players:            .res 1      ; 1 = 1-player mode, 2 = 2-player mode
active_player:          .res 1      ; 0 = Player 1, 1 = Player 2
hiscore_player_idx:     .res 1      ; Player index (0..1) during post-game high-score check
turn_banner_mode:       .res 1      ; 0 = level intro, 1 = 2P mid-wave turn resume
player_level_started:   .res 1      ; 0 = player has not yet played current level, 1 = in-progress

; ==============================================================================
; Shared BSS Allocations
; ==============================================================================
.segment "BSS"

; High score table buffer (50 bytes: 10 entries x 5 bytes)
hiscore_table:          .res 50

; Invader fleet 55-slot grid states
invader_alive_grid:     .res 55     ; 1=alive, 0=dead
invader_pos_x:          .res 55     ; logical X low byte per invader
invader_pos_x_hi:       .res 55     ; logical X high byte per invader
invader_pos_y:          .res 55     ; logical Y per invader

; Shield crater erosion masks
crater_masks:           .res 32

; Starfield palette modulation tables
star_phase_offsets:     .res 16

; Starfield twinkle & PRNG state (in BSS so ROM targets can mutate them)
star_twinkle_phase:     .res 1
star_twinkle_timer:     .res 1
lfsr_state:             .res 2

; Formatted lives HUD buffer ("3 <tank> <tank>       \0")
str_lives:              .res 16

; Formatted Mystery UFO popup buffer (" 50\0", "100\0", "150\0", "300\0", or "   \0")
str_ufo_popup:          .res 4

; Formatted pre-level / turn intro banner buffer ("PLAYER 1 - LEVEL 65535\0")
str_level_banner:       .res 24

; Dual-player score mirror (always reflects each player's current score for HUD)
p1_score:               .res 2
p2_score:               .res 2

; Inactive-player state snapshot (swapped in-place on 2-player turn switches)
; Order of scalar bytes MUST match swap_zp_addrs in src/game.s.
p_saved_scalars:
p_saved_current_wave:       .res 1
p_saved_current_level:      .res 2
p_saved_player_lives:       .res 1
p_saved_player_score:       .res 2
p_saved_bonus_life_awarded: .res 1
p_saved_level_started:      .res 1
p_saved_invaders_alive_cnt: .res 1
p_saved_invader_cursor:     .res 1
p_saved_invader_dir:        .res 1
p_saved_invader_edge_hit:   .res 1
p_saved_invader_origin_x:   .res 2
p_saved_invader_origin_y:   .res 2
p_saved_invader_anim_frame: .res 1
p_saved_invader_min_x:      .res 2
p_saved_invader_max_x:      .res 2
p_saved_invader_drop_req:   .res 1
p_saved_invader_step_timer: .res 1
p_saved_march_tempo:        .res 1
p_saved_march_idx:          .res 1

; Contiguous 220-byte saved invader formation arrays (matches invader_alive_grid..invader_pos_y)
p_saved_invader_alive_grid: .res 55
p_saved_invader_pos_x:      .res 55
p_saved_invader_pos_x_hi:   .res 55
p_saved_invader_pos_y:      .res 55

; Compact 4-bunker destructible shield snapshot (16 rows x 4 bunkers x 6 bytes = 384 bytes)
p_saved_shield_bunkers:     .res 384

; 4-Sprite (16x16) Particle-Burst Explosion State (UFO & Player Tank)
exp_active:             .res 1      ; 0=inactive, 1=UFO burst, 2=Tank burst
exp_x_sub:              .res 4      ; Fractional X subpixel (0..255)
exp_x_lo:               .res 4      ; Signed 16-bit logical X low byte
exp_x_hi:               .res 4      ; Signed 16-bit logical X high byte
exp_y_sub:              .res 4      ; Fractional Y subpixel (0..255)
exp_y_lo:               .res 4      ; Signed 16-bit logical Y low byte
exp_y_hi:               .res 4      ; Signed 16-bit logical Y high byte
exp_vx_sub:             .res 4      ; Signed 8.8 X velocity fractional byte
exp_vx_lo:              .res 4      ; Signed 8.8 X velocity integer byte
exp_vy_sub:             .res 4      ; Signed 8.8 Y velocity fractional byte
exp_vy_lo:              .res 4      ; Signed 8.8 Y velocity integer byte
exp_timer:              .res 4      ; Remaining ticks per particle (0=expired)
exp_frame:              .res 4      ; Frame index 0..3 within burst, or $FF when hidden
