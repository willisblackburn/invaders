; ==============================================================================
; tests/c_wrappers.s - C-to-65C02 Assembly Calling Wrappers
; Conforms to cc65 __fastcall__ calling conventions.
; ==============================================================================

.setcpu "65C02"

; Import cc65 runtime helpers
.import popa, popax

; ------------------------------------------------------------------------------
; Zero Page & BSS Symbol Bindings for C
; ------------------------------------------------------------------------------
.code

; Zero Page Exports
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
.export _ufo_score_idx          = ufo_score_idx
.export _ufo_score_col          = ufo_score_col

.export _sound_march_tempo      = sound_march_tempo
.export _sound_march_timer      = sound_march_timer
.export _sound_march_idx        = sound_march_idx
.export _sfx_laser_timer        = sfx_laser_timer
.export _sfx_explosion_timer    = sfx_explosion_timer
.export _sfx_ufo_state          = sfx_ufo_state
.export _sfx_ufo_timer          = sfx_ufo_timer

.export _shield_px_x            = shield_px_x
.export _shield_px_y            = shield_px_y
.export _crater_type            = crater_type
.export _hit_target_type        = hit_target_type
.export _hit_target_id          = hit_target_id

.export _hiscore_rank           = hiscore_rank
.export _hiscore_char_idx       = hiscore_char_idx
.export _hiscore_cursor_char    = hiscore_cursor_char
.export _title_blink_timer      = title_blink_timer
.export _key_debounce           = key_debounce
.export _current_level          = current_level
.export _level_intro_timer      = level_intro_timer
.export _num_players            = num_players
.export _active_player          = active_player
.export _hiscore_player_idx     = hiscore_player_idx
.export _turn_banner_mode       = turn_banner_mode

; BSS Buffer Exports
.export _hiscore_table          = hiscore_table
.export _p1_score               = p1_score
.export _p2_score               = p2_score
.export _invader_alive_grid     = invader_alive_grid
.export _invader_pos_x          = invader_pos_x
.export _invader_pos_x_hi       = invader_pos_x_hi
.export _invader_pos_y          = invader_pos_y
.export _crater_masks           = crater_masks
.export _str_lives              = str_lives
.export _str_ufo_popup          = str_ufo_popup
.export _str_level_banner       = str_level_banner
.export _exp_active             = exp_active
.export _exp_x_lo               = exp_x_lo
.export _exp_x_hi               = exp_x_hi
.export _exp_y_lo               = exp_y_lo
.export _exp_y_hi               = exp_y_hi
.export _exp_timer              = exp_timer
.export _exp_frame              = exp_frame

; ------------------------------------------------------------------------------
; Subsystem 1: Invaders Engine Wrappers
; ------------------------------------------------------------------------------
.export _invaders_init
_invaders_init:
        jmp     invaders_init

.export _invaders_step_one
_invaders_step_one:
        jmp     invaders_step_one

.export _invaders_check_low
_invaders_check_low:
        jsr     invaders_check_low
        ldx     #0                      ; Return byte in A (promoted to int in AX)
        rts

.export _invaders_kill
_invaders_kill:
        ; Input: invader_idx in A
        jmp     invaders_kill

; ------------------------------------------------------------------------------
; Subsystem 2: Collisions Wrappers
; ------------------------------------------------------------------------------
.export _collisions_check_all
_collisions_check_all:
        jmp     collisions_check_all

.export _collision_player_missile_vs_shields
_collision_player_missile_vs_shields:
        jmp     collision_player_missile_vs_shields

.export _collision_player_missile_vs_invaders
_collision_player_missile_vs_invaders:
        jmp     collision_player_missile_vs_invaders

.export _collision_player_missile_vs_ufo
_collision_player_missile_vs_ufo:
        jmp     collision_player_missile_vs_ufo

.export _collision_invader_missiles_vs_shields
_collision_invader_missiles_vs_shields:
        jmp     collision_invader_missiles_vs_shields

.export _collision_invader_missiles_vs_player
_collision_invader_missiles_vs_player:
        jmp     collision_invader_missiles_vs_player

.export _collision_missile_vs_missile
_collision_missile_vs_missile:
        jmp     collision_missile_vs_missile

; ------------------------------------------------------------------------------
; Subsystem 3: Shields Wrappers
; ------------------------------------------------------------------------------
.export _shields_init
_shields_init:
        jmp     shields_init

.export _shield_check_collision
_shield_check_collision:
        ; Prototype: unsigned char shield_check_collision(unsigned int x, unsigned int y)
        ; y is in AX (last arg)
        ; x is pushed on cc65 stack
        sta     shield_px_y
        stx     shield_px_y+1
        jsr     popax                   ; Pop x into AX
        sta     shield_px_x
        stx     shield_px_x+1
        jsr     shield_check_collision
        lda     #0
        rol     A                       ; Rotate Carry bit into Bit 0
        ldx     #0
        rts

.export _shield_erode_crater
_shield_erode_crater:
        ; Prototype: void shield_erode_crater(unsigned int x, unsigned int y, unsigned char type)
        ; type is in A (last arg)
        sta     crater_type
        jsr     popax                   ; Pop y into AX
        sta     shield_px_y
        stx     shield_px_y+1
        jsr     popax                   ; Pop x into AX
        sta     shield_px_x
        stx     shield_px_x+1
        jmp     shield_erode_crater

; ------------------------------------------------------------------------------
; Subsystem 4: Scoring & Wave Progression Wrappers
; ------------------------------------------------------------------------------
.export _game_next_wave
_game_next_wave:
        jmp     game_next_wave

.export _score_add_points
_score_add_points:
        ; Input: AX = points to add (A = low byte, X = high byte)
        clc
        adc     player_score
        sta     player_score
        txa
        adc     player_score+1
        sta     player_score+1
        jmp     check_bonus_life

; ------------------------------------------------------------------------------
; Subsystem 4 & 5: High Score & File I/O Wrappers
; ------------------------------------------------------------------------------
.export _highscore_init
_highscore_init:
        jmp     highscore_init

.export _highscore_load
_highscore_load:
        jmp     highscore_load

.export _highscore_save
_highscore_save:
        jmp     highscore_save

.export _highscore_check
_highscore_check:
        ; Prototype: signed char highscore_check(unsigned int score)
        ; score is in AX
        sta     player_score
        stx     player_score+1
        jsr     highscore_check
        ldx     #0
        cmp     #$FF
        bne     :+
        dex                             ; if $FF, return -1 ($FFFF in AX)
:
        rts

.export _highscore_insert
_highscore_insert:
        ; Prototype: void highscore_insert(unsigned char rank)
        ; rank is in A
        jmp     highscore_insert

; ------------------------------------------------------------------------------
; Subsystem 6: Sound Wrappers
; ------------------------------------------------------------------------------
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

.export _sfx_play_ufo_explosion
_sfx_play_ufo_explosion:
        jmp     sfx_play_ufo_explosion

.export _sfx_play_invader_explosion
_sfx_play_invader_explosion:
        jmp     sfx_play_invader_explosion

.export _sfx_play_tank_explosion
_sfx_play_tank_explosion:
        jmp     sfx_play_tank_explosion

.export _shield_erode_low_invaders
_shield_erode_low_invaders:
        jmp     shield_erode_low_invaders

.export _ufo_init
_ufo_init:
        jmp     ufo_init

.export _ufo_update
_ufo_update:
        jmp     ufo_update

.export _ufo_clear_popup
_ufo_clear_popup:
        jmp     ufo_clear_popup

.export _game_start_new
_game_start_new:
        jmp     game_start_new

.export _game_step_playing
_game_step_playing:
        jmp     game_step_playing

.export _missiles_init
_missiles_init:
        jmp     missiles_init

.export _player_missile_fire
_player_missile_fire:
        jmp     player_missile_fire

.export _missiles_update
_missiles_update:
        jmp     missiles_update

.export _graphics_init
_graphics_init:
        jmp     graphics_init

.export _graphics_hide_gameplay
_graphics_hide_gameplay:
        jmp     graphics_hide_gameplay

.export _update_player_sprite
_update_player_sprite:
        jmp     update_player_sprite

.export _update_ufo_sprite
_update_ufo_sprite:
        jmp     update_ufo_sprite

.export _update_missile_sprites
_update_missile_sprites:
        jmp     update_missile_sprites

.export _update_explosion_sprites
_update_explosion_sprites:
        jmp     update_explosion_sprites

.export _explosions_init
_explosions_init:
        jmp     explosions_init

.export _explosions_spawn_ufo
_explosions_spawn_ufo:
        jmp     explosions_spawn_ufo

.export _explosions_spawn_tank
_explosions_spawn_tank:
        jmp     explosions_spawn_tank

.export _explosions_update
_explosions_update:
        jmp     explosions_update

.export _player_init
_player_init:
        jmp     player_init

.export _player_move_left
_player_move_left:
        jmp     player_move_left

.export _player_move_right
_player_move_right:
        jmp     player_move_right

.export _player_kill
_player_kill:
        jmp     player_kill

.export _title_screen_init
_title_screen_init:
        jmp     title_screen_init

.export _title_screen_update
_title_screen_update:
        jmp     title_screen_update

.export _hud_update_lives
_hud_update_lives:
        jmp     hud_update_lives

.export _level_banner_show
_level_banner_show:
        jmp     level_banner_show

.export _level_banner_clear
_level_banner_clear:
        jmp     level_banner_clear

.export _hud_update_score
_hud_update_score:
        jmp     hud_update_score

.export _initials_screen_init
_initials_screen_init:
        jmp     initials_screen_init

.export _initials_screen_update
_initials_screen_update:
        jmp     initials_screen_update

.export _game_hiscore_continue
_game_hiscore_continue:
        jmp     game_hiscore_continue

.export _hal_read_input
_hal_read_input:
        jsr     hal_read_input
        ldx     #0
        rts

; ------------------------------------------------------------------------------
; Mock Hardware Environment & OS Stub Helpers
; ------------------------------------------------------------------------------
.export _install_os_stubs
_install_os_stubs:
        ldx     #0
@loop:
        lda     os_stub_table, x
        sta     $E000, x
        inx
        cpx     #(12 * 3)
        bne     @loop
        rts

stub_os_handler:
        clc
        lda     #0
        rts

os_stub_table:
        jmp     stub_os_handler         ; $E000 API_EXEC
        jmp     stub_os_handler         ; $E003 API_VCGALAYER
        jmp     stub_os_handler         ; $E006 API_OPEN
        jmp     stub_os_handler         ; $E009 API_CLOSE
        jmp     stub_os_handler         ; $E00C API_GET
        jmp     stub_os_handler         ; $E00F API_PUT
        jmp     stub_os_handler         ; $E012 API_READ
        jmp     stub_os_handler         ; $E015 API_WRITE
        jmp     stub_os_handler         ; $E018 API_STATUS
        jmp     stub_os_handler         ; $E01B API_XIO
        jmp     stub_os_handler         ; $E01E API_DEVADD
        jmp     stub_os_handler         ; $E021 API_LOAD

.export _reset_mock_environment
_reset_mock_environment:
        jsr     _install_os_stubs
        stz     current_wave
        lda     #1
        sta     current_level
        stz     current_level+1
        stz     player_die_timer
        stz     level_intro_timer
        stz     ufo_score_timer
        stz     exp_active
        ; Zero out shield memory $A000-$AFFF
        lda     #0
        tax
@shield_clear:
        sta     $A000, x
        sta     $A100, x
        sta     $A200, x
        sta     $A300, x
        sta     $A400, x
        sta     $A500, x
        sta     $A600, x
        sta     $A700, x
        sta     $A800, x
        sta     $A900, x
        inx
        bne     @shield_clear

        ; Zero out keyboard matrix $D080-$D08F
        lda     #0
        ldx     #0
@kbd_clear:
        sta     $D080, x
        inx
        cpx     #16
        bne     @kbd_clear

        ; Idle active-low Atari joystick GPIO registers high ($FF = released)
        lda     #$FF
        sta     JOY1_GPIO_IN
        sta     JOY2_GPIO_IN

        ; Default to 1-player mode, Player 1 active
        lda     #1
        sta     num_players
        stz     active_player
        stz     hiscore_player_idx
        stz     turn_banner_mode
        rts
