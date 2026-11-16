; ==============================================================================
; src/hal.inc - Hardware Abstraction Layer (HAL) Contract
; ==============================================================================
; Shared interface between the platform-independent Space Invaders engine (src/)
; and the platform-specific implementations:
;   - vc83/   : VC83 Retrocomputer (VCGA 2.0, Bus Accelerator, VCSS, FAT32 OS)
;   - ac6502/ : AC6502 Homebrew Computer (6502-PICOVDP, SID, 65C22 VIA, CF BIOS)
; ==============================================================================

; --- Normalized Input Bitmask (returned in A by hal_read_input) ---
INPUT_LEFT              = %00000001     ; Move tank left / cycle initial prev
INPUT_RIGHT             = %00000010     ; Move tank right / cycle initial next
INPUT_FIRE              = %00000100     ; Fire laser / start game / confirm initial
INPUT_ESC               = %00001000     ; Return to title / exit to system
INPUT_ENTER             = %00010000     ; Confirm initial entry

; --- Normalized Key Codes (returned in A by hal_get_key) ---
KEY_CODE_NONE           = $00
KEY_CODE_BS             = $08
KEY_CODE_ENTER          = $0D
KEY_CODE_ESC            = $1B
KEY_CODE_SPACE          = $20
KEY_CODE_DEL            = $7F
KEY_CODE_RIGHT          = $87
KEY_CODE_LEFT           = $88

; ==============================================================================
; Platform HAL Entry Points (implemented by vc83/ and ac6502/)
; ==============================================================================
;
; Timing & System:
;   hal_wait_vblank         - Block until next 60 Hz vertical blanking interval
;   hal_exit_to_system      - Exit game to host OS / BASIC (or RTS on cartridge)
;
; Input:
;   hal_read_input          - Poll held controls; out: A = INPUT_* bitmask
;   hal_flush_keys          - Drain queued keystrokes before initials entry
;   hal_get_key             - Non-blocking key poll; out: A = ASCII/KEY_CODE_* (0 if none)
;
; Video & Sprites:
;   graphics_init           - Initialize video hardware, layers, palettes, starfield, sprites
;   graphics_update_starfield - 60 Hz starfield palette twinkle update
;   graphics_show_gameplay  - Enable gameplay shield layer & sprites
;   graphics_hide_gameplay  - Hide gameplay shield layer & sprites for UI screens
;   graphics_clear_layer2   - Clear all 55 invader visuals
;   blit_invader            - Update invader visual: A=idx (0..54), X=frame (0..4), Y=erase (0/1)
;   update_player_sprite    - Sync player tank hardware sprite from player_alive/x/y
;   update_ufo_sprite       - Sync mystery UFO hardware sprite from ufo_active/x/y
;   update_missile_sprites  - Sync player missile & 3 alien missile hardware sprites
;   update_explosion_sprites - Sync 4-sprite 16x16 explosion burst hardware sprites
;   draw_string_l0          - Draw NUL-terminated string at (ptr1) to col A (0..39), row X (0..24)
;   draw_string_l0_fg       - Draw NUL-terminated string at (ptr1) to col A, row X in front of sprites
;   draw_char_l0            - Draw glyph A to col X (0..39), row Y (0..24)
;   clear_l0_rows           - Fill text rows A..X (inclusive, 0..24) with TILE_SPACE
;
; Shields Buffer Hooks:
;   hal_select_shields      - Map shield buffer memory before access
;   hal_sync_shields        - Sync all 4 bunkers from SHIELD_BUF_BASE to video hardware
;   hal_sync_shield_crater  - Sync bunker at shield_px_x from SHIELD_BUF_BASE to video hardware
;
; Audio:
;   sound_init              - Initialize audio hardware and sequencer state
;   sound_tick              - 60 Hz audio tick (march tempo, SFX envelopes, music score)
;   sfx_play_march          - Trigger next note of 4-note bass invader march
;   sfx_play_laser          - Trigger player laser launch SFX
;   sfx_start_ufo           - Start continuous UFO warble SFX
;   sfx_stop_ufo            - Stop continuous UFO warble SFX
;   sfx_play_ufo_explosion  - Trigger UFO crash warble spiral + explosion blast SFX
;   sfx_play_invader_explosion - Trigger invader hit explosion SFX
;   sfx_play_tank_explosion - Trigger player tank destruction explosion SFX
;
; High-Score Storage:
;   hal_hiscore_load        - Load 50-byte INVSCORE.DAT into hiscore_table (C=0 ok, C=1 err)
;   hal_hiscore_save        - Save 50-byte hiscore_table to INVSCORE.DAT
