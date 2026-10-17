; ==============================================================================
; .agents/teamwork/m3_auditor_1/sound_harness.s
; Standalone 65C02 test harness for sound.s under sim65
; ==============================================================================

.setcpu "65C02"

.include "config.inc"
.include "os.inc"
.include "vcga.inc"
.include "vcss.inc"
.include "accel.inc"

.segment "ZEROPAGE"

.export _game_state             = game_state
.export _invaders_alive_cnt     = invaders_alive_cnt
.export _sound_march_tempo      = sound_march_tempo
.export _sound_march_timer      = sound_march_timer
.export _sound_march_idx        = sound_march_idx
.export _sfx_laser_timer        = sfx_laser_timer
.export _sfx_explosion_timer    = sfx_explosion_timer
.export _sfx_ufo_state          = sfx_ufo_state
.export _music_seq_ptr          = music_seq_ptr
.export _music_seq_timer        = music_seq_timer
.export _music_tempo_cnt        = music_tempo_cnt

game_state:             .res 1
invaders_alive_cnt:     .res 1
sound_march_tempo:      .res 1
sound_march_timer:      .res 1
sound_march_idx:        .res 1
sfx_laser_timer:        .res 1
sfx_explosion_timer:    .res 1
sfx_ufo_state:          .res 1
music_seq_ptr:          .res 2
music_seq_timer:        .res 1
music_tempo_cnt:        .res 1

.segment "CODE"

.include "sound.s"

; C calling wrappers
.export _sound_init
_sound_init:
        jmp     sound_init

.export _sound_tick
_sound_tick:
        jmp     sound_tick

.export _sfx_play_march
_sfx_play_march:
        jmp     sfx_play_march

.export _sfx_play_laser
_sfx_play_laser:
        jmp     sfx_play_laser

.export _sfx_start_ufo
_sfx_start_ufo:
        jmp     sfx_start_ufo

.export _sfx_stop_ufo
_sfx_stop_ufo:
        jmp     sfx_stop_ufo

.export _sfx_play_invader_explosion
_sfx_play_invader_explosion:
        jmp     sfx_play_invader_explosion

.export _sfx_play_tank_explosion
_sfx_play_tank_explosion:
        jmp     sfx_play_tank_explosion
