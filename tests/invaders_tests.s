; ==============================================================================
; tests/invaders_tests.s - Test Harness Translation Unit for sim65
; Matches vc83basic tests/basic_tests.s strategy.
; ==============================================================================

.setcpu "65C02"

; Define test mode to skip production start entry point
__TEST__ = 1

; ------------------------------------------------------------------------------
; 1. System Equates & Macros
; ------------------------------------------------------------------------------
.include "config.inc"
.include "os.inc"
.include "vcga.inc"
.include "vcss.inc"
.include "accel.inc"

; ------------------------------------------------------------------------------
; 2. Game Zero Page Allocation for sim65 Test Target
.segment "ZEROPAGE"

; --- General Purpose Pointers & Scratch ---
.importzp ptr1
ptr2:                   .res 2
tmp1:                   .res 2
tmp2:                   .res 2
tmp_x:                  .res 1
tmp_y:                  .res 1
loop_cnt:               .res 1
scratch_byte:           .res 1

; --- Master Game State ---
game_state:             .res 1      ; 0=Title, 1=Play, 2=Player Die, 3=Game Over, 4=Initials
current_wave:           .res 1      ; Wave index (0..4, lowers fleet by 8px each wave)
player_lives:           .res 1      ; Remaining player tanks (starts at 3)
player_score:           .res 2      ; 16-bit little-endian binary score
high_score:             .res 2      ; Current session top score
bonus_life_awarded:     .res 1      ; 1 if 1,500 bonus tank was granted, else 0
game_frame_cnt:         .res 2      ; 16-bit running game tick counter
vblank_flag:            .res 1      ; Flag set by VBLANK sync

player_x:               .res 2      ; 16-bit screen X coordinate
player_y:               .res 2      ; 16-bit screen Y coordinate
player_alive:           .res 1      ; 1=active, 0=destroyed
player_die_timer:       .res 1      ; Explosion countdown timer

p_missile_active:       .res 1      ; 0=inactive, 1=in flight
p_missile_x:            .res 2      ; 16-bit screen X coordinate
p_missile_y:            .res 2      ; 16-bit screen Y coordinate
p_missile_tile:         .res 1      ; Sprite tile index
p_missile_cooldown:     .res 1      ; Firing lockout counter

invaders_alive_cnt:     .res 1      ; Count of living invaders (0..55)
invader_cursor:         .res 1      ; Stepping cursor (0..54)
invader_dir:            .res 1      ; 0 = right (+2px), 1 = left (-2px)
invader_edge_hit:       .res 1      ; Flag: 1 if boundary touched during current fleet scan
invader_origin_x:       .res 2      ; Top-left logical anchor X of formation
invader_origin_y:       .res 2      ; Top-left logical anchor Y of formation
invader_anim_frame:     .res 1      ; Animation frame toggle (0 or 1)
invader_min_x:          .res 2      ; Leftmost alive invader screen X
invader_max_x:          .res 2      ; Rightmost alive invader screen X
invader_drop_request:   .res 1      ; 1 = fleet must drop 8px on next fleet cycle
invader_step_timer:     .res 1      ; Frame delay timer between steps
invader_exp_timer:      .res 1      ; Invader explosion animation countdown (0..9)
invader_exp_idx:        .res 1      ; Index (0..54) of currently exploding invader

im_active:              .res 3      ; 3 bytes: 1 if active, 0 if free
im_x:                   .res 6      ; 3 x 16-bit screen X
im_y:                   .res 6      ; 3 x 16-bit screen Y
im_anim_frame:          .res 3      ; 3 bytes: cycling animation frame
im_type:                .res 3      ; 3 bytes: 0=rolling, 1=plunger, 2=squiggly
im_reload_timer:        .res 1      ; Countdown until next invader can drop bomb

ufo_active:             .res 1      ; 0=inactive, 1=flying across top
ufo_x:                  .res 2      ; 16-bit screen X coordinate
ufo_y:                  .res 2      ; 16-bit screen Y coordinate ($0040)
ufo_dir:                .res 1      ; 0=left-to-right, 1=right-to-left
ufo_timer:              .res 2      ; 16-bit countdown until next UFO appearance
ufo_score_timer:        .res 1      ; Display timer for mystery score popup
ufo_last_score:         .res 1      ; Points awarded (50, 100, 150, 300)

sound_march_tempo:      .res 1      ; Interval between march notes = max(4, alive)
sound_march_timer:      .res 1      ; March countdown timer
sound_march_idx:        .res 1      ; 0..3 note index in descending bass sequence
sfx_laser_timer:        .res 1      ; Laser SFX duration timer
sfx_explosion_timer:    .res 1      ; Explosion SFX duration timer
sfx_ufo_state:          .res 1      ; 1=UFO continuous warble active
music_seq_ptr:          .res 2      ; Pointer to active byte in music score
music_seq_timer:        .res 1      ; Ticks until next music event
music_tempo_cnt:        .res 1      ; Music tempo prescaler

shield_px_x:            .res 2      ; Logical collision coordinate X (0..319)
shield_px_y:            .res 2      ; Logical collision coordinate Y (144..175)
crater_type:            .res 1      ; 0=player missile (upward), 1=alien bomb (downward)
hit_target_type:        .res 1      ; Collision result identifier
hit_target_id:          .res 1      ; Sub-target ID (invader index 0..54)

hiscore_rank:           .res 1      ; Qualifying rank (0..9) or $FF
hiscore_char_idx:       .res 1      ; Active initial position (0..2)
hiscore_cursor_char:    .res 1      ; Current selected letter ('A'..'Z')
title_blink_timer:      .res 1      ; "PRESS SPACE" blink counter
key_debounce:           .res 2      ; Input debounce timers

; ------------------------------------------------------------------------------
; 3. Low RAM Allocations ($0400-$07FF)
; ------------------------------------------------------------------------------
.segment "BSS"
hiscore_table:          .res 50     ; $0400-$0431
invader_alive_grid:     .res 55     ; 1=alive, 0=dead
invader_pos_x:          .res 55     ; logical X low byte per invader
invader_pos_x_hi:       .res 55     ; logical X high byte per invader
invader_pos_y:          .res 55     ; logical Y per invader
crater_masks:           .res 32     ; $0500-$051F
star_phase_offsets:     .res 16     ; $0580-$058F

; ------------------------------------------------------------------------------
; 4. Code Inclusions
; ------------------------------------------------------------------------------
.segment "CODE"
.include "artwork.s"
.include "graphics.s"
.include "sound.s"
.include "invaders_engine.s"
.include "player.s"
.include "missiles.s"
.include "shields.s"
.include "collisions.s"
.include "highscore.s"
.include "title.s"
.include "game.s"

.include "c_wrappers.s"
