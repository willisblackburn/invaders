# Design

## Context

See `proposal.md` for motivation and `specs/` for behavioral requirements.

VC83 Invaders shares a platform-independent 65C02 game engine (`src/*.s`) across two HAL targets:
- **VC83 (`src/vc83/`)**: 4-layer VCGA 2.0 video (`Layer 0` HUD/text tilemap always composited above `Layer 1` shields and `Layer 2` invaders) plus 32 hardware sprites and 8-voice VCSS audio.
- **AC6502 (`src/ac6502/`)**: 2-layer PICOVDP video (`Layer 0` starfield, `Layer 1` HUD/text/shields tilemap) plus 64 hardware sprites and 4-voice PSG audio inside a 16 KB cartridge ROM (`$C000–$FFF9`).

Zero-page state (`src/state.inc`) currently occupies `$80..$ED` (110 of 128 available bytes in `$80..$FF`), leaving 18 bytes free on both platforms. Unit tests (`tests/*.c`) compile engine modules with `-D__TEST__` and execute on `sim65`, while end-to-end tests (`tests/sim_e2e_test.py`, `tests/ac6502_e2e_test.py`) drive full emulator sessions.

## Goals / Non-Goals

**Goals:**
- Remove `"CREDIT 00"` cleanly without leaving stale characters or requiring extra HUD redraw work.
- Implement a deterministic 90-frame (`1500 ms` at 60 Hz) `"LEVEL {n}"` pre-level state that renders visibly in front of the invader formation on both VCGA and PICOVDP while keeping playfield logic and march audio silent.
- Clamp wave starting altitude just above the shield bunkers (`invader_origin_y = 76`) with monotonic 16-bit level numbering (`1..65535`).
- Scale invader missile reload timing monotonically on Levels 7+ using 8-bit arithmetic up to continuous saturation of the cross-platform 3-missile hardware sprite ceiling.

**Non-Goals:**
- Increasing concurrent invader missile slots beyond 3 (precluded by AC6502's 64-sprite hardware ceiling without dropping invaders or explosion particles).
- Changing invader missile pixel velocity (`MISSILE_INV_SPD = 2`) or horizontal march step speeds.
- Adding coin/credit bookkeeping or free-play configuration toggles.

## Decisions

### 1. Remove `"CREDIT 00"` at the Source
Delete `str_credit` from `src/title.s` along with its three `graphics_draw_text` call sites (`title_screen_init` and `hud_redraw_gameplay` in `src/title.s`, plus boot `graphics_init` in `src/vc83/graphics.s`).
- **Rationale**: Both HALs initialize all tilemap cells to `TILE_SPACE` (`$20`), and `hud_update_lives` only writes columns `1..12` on Row 24. Removing the draw calls leaves columns `28..39` blank across all screens with zero runtime cost and saves ROM bytes on AC6502.

### 2. Monotonic Level Counter + Clamped Wave Index
Add a 16-bit 1-based `current_level` (`word` in ZP, initialized to `1` in `game_start_new`, incremented with 16-bit saturating increment at `$FFFF` in `game_next_wave`) alongside the existing 8-bit 0-based `current_wave` (`0..255`, initialized to `0`, incremented with 8-bit saturation at `$FF` instead of wrapping to `0` at `5`).
- **Altitude clamping**: Set `MAX_WAVE_DROPS = 5` (`WAVE_DROP_PX = 8`, `INVADER_START_Y = 36`). Compute `drop_waves = min(current_wave, MAX_WAVE_DROPS)` so `invader_origin_y = 36 + drop_waves * 8`:
  - Levels `1..6` (`current_wave = 0..5`): `invader_origin_y = 36, 44, 52, 60, 68, 76`.
  - At `invader_origin_y = 76` (Level 6+), Row 4 (`+64`) occupies `Y = 140..147`. Its top (`140`) is above `SHIELD_TOP_Y` (`144`, so `invaders_check_low` does not trigger shield contact erosion at spawn), and its bottom pixel (`147`) sits **4 pixels above** the visible bunker pixels (`Y = 152..167`). One additional 8 px drop (`origin_y = 84`, Row 4 `Y = 148..155`) would overlap the bunkers on frame 0.
- **Alternatives considered**: Keeping only 8-bit `current_wave` and deriving `LEVEL {n}` as `current_wave + 1` would cap or wrap displayed level numbers after 255; a 2-byte `current_level` reuses the existing 16-bit decimal formatter (`format_dec16` / `dec_buffer` in `src/highscore.s`) cleanly.

### 3. Pre-Level `"LEVEL {n}"` Intro Lifecycle and PICOVDP Z-Priority
Add a 1-byte ZP `level_intro_timer` (`LEVEL_INTRO_FRAMES = 90`) and Row 12 banner helpers (`level_banner_show` / `level_banner_clear` in `src/title.s` backed by HAL tile/attribute support):
- **State initialization**:
  - `game_start_new` sets `current_level = 1`, `current_wave = 0`, and `level_intro_timer = 0`.
  - `game_start_playing` (Title → Level 1) and `game_next_wave` (wave cleared → Level `n`) put the playfield into its full starting configuration—including calling `player_init` in `game_next_wave` so the player tank returns to centered `X = 152` alongside restored shields, 55 invaders, cleared missiles/UFO/popups/explosions, and refreshed HUD—set `level_intro_timer = 90`, and call `level_banner_show` (guarded by `.ifndef __TEST__` only around pure hardware-VRAM calls if not stubbed, or routed through existing `graphics_draw_text` stub in `tests/invaders_tests.s`).
  - **Rationale for arming in `game_start_playing` / `game_next_wave`**: `game_start_new` is the raw data-reset primitive invoked directly by `sim65` unit tests that set up immediate mid-gameplay collision fixtures (`game_start_new(); game_state = 1; game_step_playing();`), whereas `game_start_playing` and `game_next_wave` are the exact level-entry transitions.
- **Frame stepping & audio**:
  - In `game_step_playing`, after checking `KEY_ESC` (which clears any active banner, zeroes `level_intro_timer`, and returns to Title), check `level_intro_timer`: if non-zero, decrement it; if that decrement reaches `0`, call `level_banner_clear`; in either case return immediately before `player_update`, `missiles_update`, `ufo_update`, `invaders_step`, and collision checks. Thus the banner stays visible for 90 rendered frames (`90 -> 89` on frame 1 ... `1 -> 0` and cleared at the end of frame 90, with active play beginning on frame 91).
  - In both `src/vc83/sound.s` and `src/ac6502/sound.s` (`sound_tick` `@check_march`), skip invader march triggers when `level_intro_timer != 0` (matching the existing `player_die_timer != 0` guard).
- **Centering & Cross-Platform Z-Priority**:
  - Format `"LEVEL "` followed by the ASCII digits of `current_level` (trimming leading spaces from `format_dec16`) into a small BSS buffer (`"LEVEL 1"` = 7 chars → `col = (40 - 7) / 2 = 16` on `row = 12`, `Y = 96..103`).
  - **VC83**: `graphics_draw_text` writes to Layer 0 (`$D000`), which hardware-composites in front of Layer 2 invaders automatically.
  - **AC6502 (PICOVDP critical Z-order detail)**: Invader sprites (`Slots 6..60`) use attribute `$42` (`Priority = 1`, PICOVDP compositing level `5`), which draws **in front of** default Layer 1 tiles (`VRAM_L1_ATTR = $00`, compositing level `3`). Because Row 12 (`Y = 96..103`) overlaps the invader formation (`Y = 36..107` on Level 1; `Y = 76..147` on Level 6+), normal Layer 1 text on Row 12 would be occluded by invader sprites. Setting bit 6 (`$40`) in `VRAM_L1_ATTR` (`$1800 + 12*40 + col`) raises those Layer 1 cells to `LAYER_PRIORITY_FRONT[1]` (compositing level `6`), rendering `"LEVEL {n}"` cleanly above the invader sprites. Clearing the banner writes `$20` (`TILE_SPACE`) to `VRAM_L1_NAME` Row 12 and resets `VRAM_L1_ATTR` Row 12 to `$00`.

### 4. Cross-Platform Sprite Ceiling & Level 7+ Firing Rate Scaling
- **Hardware sprite ceiling proof (`3` concurrent invader missiles)**:
  - **VC83 (VCGA)**: 32 sprites (`0..3`: 16×16 melded tank; `4..7`: 16×16 melded UFO; `8`: player missile; `9..11`: 3 invader missiles; `12..27`: four 16×16 melded explosion burst particles; `28..31`: unused).
  - **AC6502 (PICOVDP)**: **64 sprites maximum (`REG_SPRCOUNT = 64`)**, all 64 allocated during gameplay:
    - `Slot 0`: Player tank (shared with tank explosion particle 3)
    - `Slot 1`: Mystery UFO (shared with UFO explosion particle 3)
    - `Slot 2`: Player missile
    - `Slots 3..5`: **3 invader missiles**
    - `Slots 6..60`: **55 invaders** (`11 × 5`)
    - `Slots 61..63`: **3 dedicated explosion burst particles (`0..2`)**
    - Total = `1 + 1 + 1 + 3 + 55 + 3 = 64` sprites. At the start of any wave, 55 invaders + tank + player missile + UFO (or 4-particle UFO burst using Slots 1 & 61..63) require 61 sprites simultaneously, leaving **exactly 3 sprites** for invader missiles across both platforms.
- **Reload scaling formula (`src/missiles.s`)**:
  - Currently, `im_reload_timer` severely throttles firing below the 3-sprite limit (`40` initial, `max(30, invaders_alive_cnt * 2)` = `110..30` after each shot, `30` when all 3 slots are active, `15` on an empty column).
  - Define post-clamp level offset `fire_tier = clamp(current_wave - MAX_WAVE_DROPS, 0, 14)` (`0` for `current_wave <= 5` [Levels 1–6]; `1..14` for Levels `7..20+`), with `shot_reduction = fire_tier * 8` (`0..112`) and `retry_reduction = fire_tier * 2` (`0..28`):
    - **Post-shot reload**: `saturating_sub(max(30, invaders_alive_cnt * 2), shot_reduction)` (decreases by 8 frames per level from Level 7 onward, reaching `0` for small formations by Level 10 and reaching `0` even with all 55 invaders alive by Level 20).
    - **Initial wave reload (`missiles_init`)**: `saturating_sub(40, shot_reduction)`.
    - **Slot-full retry (`3` missiles already active)**: `saturating_sub(30, shot_reduction)` (reaches `0` by Level 10 so a freed slot refills on the very next frame).
    - **Empty-column retry**: `saturating_sub(15, retry_reduction)` (reaches `0` by Level 14 so empty columns advance immediately on the next frame).
  - Because `missiles_update` checks `lda im_reload_timer; beq @try_spawn_bomb`, a timer value of `0` attempts a new spawn on the very next frame, saturating all 3 invader missile sprites continuously whenever living columns exist.

## Risks / Trade-offs

- **[AC6502 Layer 1 foreground attribute left set on Row 12]** → Clear Row 12 text and reset Row 12 `VRAM_L1_ATTR` to `$00` in both `level_banner_clear` (on timer expiry) and `title_screen_init` / gameplay init so stale priority bits can never persist after ESC or state transitions.
- **[Existing tests assuming 5-wave altitude wraparound, `"CREDIT 00"`, or immediate frame-1 movement]** → Update unit tests (`scoring_test.c`, `m4_stress_test.c`, `m7_adversarial_test.c`) that explicitly asserted the old wraparound behavior, and update E2E scripts (`sim_e2e_test.py`, `ac6502_e2e_test.py`, `test_m2_graphics_challenger.py`) to verify absence of `"CREDIT 00"`, presence of `"LEVEL 1"` during the 90-frame intro, and gameplay movement/firing after the 90-frame countdown completes.
- **[AC6502 16 KB ROM space]** → Removing `str_credit` and its three draw call sites recovers ~45 bytes, offsetting the compact Row 12 banner and reload-reduction routines.
