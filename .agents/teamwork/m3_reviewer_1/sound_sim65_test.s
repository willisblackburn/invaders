; ==============================================================================
; sound_sim65_test.s - Dedicated sim65 Test Translation Unit for Sound Subsystem
; Runs in m3_reviewer_1 directory for genuine independent verification
; ==============================================================================

.setcpu "65C02"
__TEST__ = 1

.include "config.inc"
.include "os.inc"
.include "vcga.inc"
.include "vcss.inc"
.include "accel.inc"

.segment "ZEROPAGE"
.export game_state, current_wave, player_lives, player_score, high_score
.export bonus_life_awarded, game_frame_cnt, vblank_flag
.export player_x, player_y, player_alive, player_die_timer
.export p_missile_active, p_missile_x, p_missile_y, p_missile_tile, p_missile_cooldown
.export invaders_alive_cnt, invader_cursor, invader_dir, invader_edge_hit
.export invader_origin_x, invader_origin_y, invader_anim_frame
.export invader_min_x, invader_max_x, invader_drop_request, invader_step_timer
.export im_active, im_x, im_y, im_anim_frame, im_type, im_reload_timer
.export ufo_active, ufo_x, ufo_y, ufo_dir, ufo_timer, ufo_score_timer, ufo_last_score
.export sound_march_tempo, sound_march_timer, sound_march_idx
.export sfx_laser_timer, sfx_explosion_timer, sfx_ufo_state
.export music_seq_ptr, music_seq_timer, music_tempo_cnt
.export shield_px_x, shield_px_y, crater_type, hit_target_type, hit_target_id
.export hiscore_rank, hiscore_char_idx, hiscore_cursor_char, title_blink_timer, key_debounce

; C exports
.export _game_state             = game_state
.export _current_wave           = current_wave
.export _player_lives           = player_lives
.export _player_score           = player_score
.export _high_score             = high_score
.export _bonus_life_awarded     = bonus_life_awarded
.export _game_frame_cnt         = game_frame_cnt
.export _player_x               = player_x
.export _player_y               = player_y
.export _player_alive           = player_alive
.export _player_die_timer       = player_die_timer
.export _p_missile_active       = p_missile_active
.export _p_missile_x            = p_missile_x
.export _p_missile_y            = p_missile_y
.export _p_missile_tile         = p_missile_tile
.export _p_missile_cooldown     = p_missile_cooldown
.export _invaders_alive_cnt     = invaders_alive_cnt
.export _invader_cursor         = invader_cursor
.export _invader_dir            = invader_dir
.export _invader_edge_hit       = invader_edge_hit
.export _invader_origin_x       = invader_origin_x
.export _invader_origin_y       = invader_origin_y
.export _invader_anim_frame     = invader_anim_frame
.export _invader_min_x          = invader_min_x
.export _invader_max_x          = invader_max_x
.export _invader_drop_request   = invader_drop_request
.export _invader_step_timer     = invader_step_timer
.export _im_active              = im_active
.export _im_x                   = im_x
.export _im_y                   = im_y
.export _im_anim_frame          = im_anim_frame
.export _im_type                = im_type
.export _im_reload_timer        = im_reload_timer
.export _ufo_active             = ufo_active
.export _ufo_x                  = ufo_x
.export _ufo_y                  = ufo_y
.export _ufo_dir                = ufo_dir
.export _ufo_timer              = ufo_timer
.export _ufo_score_timer        = ufo_score_timer
.export _ufo_last_score         = ufo_last_score
.export _sound_march_tempo      = sound_march_tempo
.export _sound_march_timer      = sound_march_timer
.export _sound_march_idx        = sound_march_idx
.export _sfx_laser_timer        = sfx_laser_timer
.export _sfx_explosion_timer    = sfx_explosion_timer
.export _sfx_ufo_state          = sfx_ufo_state
.export _shield_px_x            = shield_px_x
.export _shield_px_y            = shield_px_y
.export _crater_type            = crater_type
.export _hit_target_type        = hit_target_type
.export _hit_target_id          = hit_target_id
.export _hiscore_rank           = hiscore_rank
.export _hiscore_char_idx       = hiscore_char_idx
.export _hiscore_cursor_char    = hiscore_cursor_char
.export _title_blink_timer      = title_blink_timer

game_state:             .res 1
current_wave:           .res 1
player_lives:           .res 1
player_score:           .res 2
high_score:             .res 2
bonus_life_awarded:     .res 1
game_frame_cnt:         .res 2
vblank_flag:            .res 1

player_x:               .res 2
player_y:               .res 2
player_alive:           .res 1
player_die_timer:       .res 1

p_missile_active:       .res 1
p_missile_x:            .res 2
p_missile_y:            .res 2
p_missile_tile:         .res 1
p_missile_cooldown:     .res 1

invaders_alive_cnt:     .res 1
invader_cursor:         .res 1
invader_dir:            .res 1
invader_edge_hit:       .res 1
invader_origin_x:       .res 2
invader_origin_y:       .res 2
invader_anim_frame:     .res 1
invader_min_x:          .res 2
invader_max_x:          .res 2
invader_drop_request:   .res 1
invader_step_timer:     .res 1

im_active:              .res 3
im_x:                   .res 6
im_y:                   .res 6
im_anim_frame:          .res 3
im_type:                .res 3
im_reload_timer:        .res 1

ufo_active:             .res 1
ufo_x:                  .res 2
ufo_y:                  .res 2
ufo_dir:                .res 1
ufo_timer:              .res 2
ufo_score_timer:        .res 1
ufo_last_score:         .res 1

sound_march_tempo:      .res 1
sound_march_timer:      .res 1
sound_march_idx:        .res 1
sfx_laser_timer:        .res 1
sfx_explosion_timer:    .res 1
sfx_ufo_state:          .res 1
music_seq_ptr:          .res 2
music_seq_timer:        .res 1
music_tempo_cnt:        .res 1

shield_px_x:            .res 2
shield_px_y:            .res 2
crater_type:            .res 1
hit_target_type:        .res 1
hit_target_id:          .res 1

hiscore_rank:           .res 1
hiscore_char_idx:       .res 1
hiscore_cursor_char:    .res 1
title_blink_timer:      .res 1
key_debounce:           .res 2

.segment "BSS"
.export hiscore_table, invader_alive_grid, invader_pos_x, invader_pos_y, crater_masks
.export _hiscore_table          = hiscore_table
.export _invader_alive_grid     = invader_alive_grid
.export _invader_pos_x          = invader_pos_x
.export _invader_pos_y          = invader_pos_y
.export _crater_masks           = crater_masks

hiscore_table:          .res 50
invader_alive_grid:     .res 55
invader_pos_x:          .res 55
invader_pos_y:          .res 55
crater_masks:           .res 32

.segment "CODE"
.include "sound.s"

; C wrappers for sound functions
.export _sound_init, _sound_tick, _sfx_play_march, _sfx_play_laser
.export _sfx_start_ufo, _sfx_stop_ufo, _sfx_play_invader_explosion, _sfx_play_tank_explosion
.export _reset_mock_environment, _install_os_stubs

_sound_init:
        jsr     sound_init
        lda     #1                      ; Set game_state = 1 (Play mode) for unit test
        sta     game_state
        rts

_sound_tick:
        jmp     sound_tick
_sfx_play_march:
        jmp     sfx_play_march
_sfx_play_laser:
        jmp     sfx_play_laser
_sfx_start_ufo:
        jmp     sfx_start_ufo
_sfx_stop_ufo:
        jmp     sfx_stop_ufo
_sfx_play_invader_explosion:
        jmp     sfx_play_invader_explosion
_sfx_play_tank_explosion:
        jmp     sfx_play_tank_explosion

_reset_mock_environment:
        ; Clear VCSS memory mock ($C000-$C0FF)
        ldx     #0
        lda     #0
@vcss_clr:
        sta     $C000, x
        inx
        bne     @vcss_clr
        rts

_install_os_stubs:
        rts
