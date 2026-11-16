# Design

## Context

See `proposal.md` for motivation and `specs/` for behavioral requirements.

Both target platforms share the 65C02 core engine (`src/*.s`) behind `src/hal.inc`:
- **Playfield geometry**: On VC83, Layer 2 (`320x152` 4bpp bitmap, where regular `12x8` invader explosions are blitted) spans `Y = 28..179`. Both the Mystery UFO (`UFO_LOGICAL_Y = 12`) and Player Tank (`TANK_LOGICAL_Y = 184`) sit outside Layer 2 and render via hardware sprites using **Palette 3** (VC83) / **Sub-palette 3** (AC6502).
- **Palette 3 coverage**: Palette 3 already includes white (`1`), yellow (`5`), warm gold (`14`), orange (`8`), deep red (`2`), dark smoke (`9`), UFO magenta (`7`), and tank green (`10`), so both bursts can share Palette 3 without modifying any palette entries.
- **Hardware sprite budgets**:
  - **VC83 (`VCGA 2.0`)**: 32 sprites (`0..31`) in 8 groups of 4. Groups 0 (Tank) and 1 (UFO) are melded `16x16`; Group 2 (`8..11`) holds 4 unmelded `8x8` missiles; Groups 3..7 (`12..31`) and sprite tiles `146..255` (110 tiles in Bank `$A3`) are unused.
  - **AC6502 (`PICOVDP`)**: 64 hardware `16x16` sprites (`0..63`, 32/scanline limit). Currently `VDP_REG_SPRCOUNT = 61`: Slot 0 = Tank, Slot 1 = UFO, Slots 2..5 = Missiles, Slots 6..60 = 55 Invaders, leaving **Slots 61..63** unused. Cartridge ROM currently uses ~11.8 KB of 16 KB (~4.6 KB free), and Sprite Pattern VRAM (`$C000..$FBFF`) has >11 KB free. Unlike VCGA's signed 16-bit `S_X`, PICOVDP sprite X is unsigned 9-bit (`0..511`).
- **Audio hardware**:
  - **VC83 (`VCSS`)**: 8 voices, 4 timbres. Voice 4 (march) and Voice 6 (UFO) share Timbre 1 (`$C0A0`). Writing `0` to `V_VELOCITY` enters ADSR release rather than muting immediately, which caused `sfx_stop_ufo` to "bonk" when overwriting Timbre 1 with `timbre_march_data`. Voice 7 plays explosions on Timbre 3.
  - **AC6502 (`SID`)**: 3 voices. Voice 1 = March, Voice 2 = Laser / UFO warble, Voice 3 = LFSR noise explosions.

## Goals / Non-Goals

**Goals:**
- Implement one deterministic, platform-independent 4-sprite (`16x16`) particle-burst engine in `src/` used by both UFO and Tank explosions with zero sprite flickering/multiplexing on either target.
- Keep AC6502 Cartridge ROM additions under ~1.5 KB and Zero-Page additions within the 20 free ZP bytes (`$EC..$FF`), placing bulk per-particle state in `BSS`.
- Preserve compatibility with existing `sim65` unit tests (notably `sound_test.c`, which tests march tempo with `game_state = 1`, `player_alive = 0`, and `player_die_timer = 0`).

**Non-Goals:**
- Changing the regular `12x8` invader fleet explosion animation or Layer 2 blitter.
- Modifying existing Palette 0..3 RGB definitions.
- Adding per-sprite hardware scaling/flipping features that exist only on VCGA and cannot be matched on PICOVDP.

## Decisions

### 1. Shared 4-Sprite (`16x16`) Particle-Burst Engine (`src/explosions.s`)
- **Choice**: Create `src/explosions.s` (included from `game.s` or top-level translation units + `tests/invaders_tests.s`) managing a single 4-slot particle array in `BSS`:
  - `exp_active` (`0` = none, `1` = UFO burst, `2` = Tank burst)
  - Per slot `0..3`: 16-bit `8.8` fixed-point `exp_x_fp` / `exp_y_fp` (or signed 8-bit subpixel accumulators + 16-bit integer `exp_x` / `exp_y`), signed `8.8` `exp_vx` / `exp_vy`, `exp_timer`, and `exp_frame` (`0..3` within the active burst type, or `$FF` when expired).
  - Each frame (`explosions_update`): advances active slots by `(vx, vy)`, applies preset gravity (`vy += gravity`), clamps Tank particles at ground (`Y <= 184`), terminates any particle whose integer `X < 0` or `X > 304` (preventing unsigned 9-bit X wrap on PICOVDP), selects the `16x16` animation frame (`0..3` UFO or `4..7` Tank) from the slot's remaining timer with slight per-slot stagger so all 4 sprites do not step frames in rigid lockstep, and calls HAL `update_explosion_sprites`.
- **Why over 8+ single-dot particles**: 4 `16x16` sprites map 1:1 to guaranteed hardware slots on AC6502 even when all 55 invaders and 4 missiles are active, while combining sub-sprite pixel dispersion across 4 `16x16` frames with hardware X/Y motion yields 15–20+ visible moving fragments spanning `64–80px`.
- **Mutual exclusion**: Freezing gameplay and cancelling any active UFO burst when the Tank is hit guarantees UFO and Tank bursts never compete for the 4 sprite slots.

### 2. Platform Sprite Mapping (`update_explosion_sprites` in HAL)
- **VC83 (`src/vc83/graphics.s`)**:
  - Set `VCGA_SPRITE_MELD = $7B` (`%01111011`) in `graphics_init` so Groups 3..6 (`Sprites 12..27`) operate as 4 dedicated `16x16` melded sprites alongside Group 0 (Tank) and Group 1 (UFO).
  - `update_explosion_sprites` updates each group's root `S_X`, `S_Y`, `S_FLAGS`, and writes the 4 quadrant tile indices (`base + 0..3`) to the group's 4 sprite slots. `graphics_hide_gameplay` also disables Groups 3..6.
- **AC6502 (`src/ac6502/graphics.s`)**:
  - Set `VDP_REG_SPRCOUNT = 64` in `graphics_init` and `graphics_hide_gameplay` (parking all 64 slots).
  - Map explosion slots `0..2` to `Slots 61..63` (`$20F4..$20FF`) and explosion slot `3` to `Slot 1` (`AC_SPR_UFO`, when `exp_active == 1`) or `Slot 0` (`AC_SPR_TANK`, when `exp_active == 2`). When `exp_active` transitions back to `0`, park `Slots 61..63` (and `Slot 0`/`1` via `update_player_sprite`/`update_ufo_sprite`) at `Y = $F0`.

### 3. Artwork & Asset Pipeline (`assets/sprites.png` + `tools/generate_assets.py`)
- **Choice**: Extend `assets/sprites.png` from `16x32` to `16x160` (10 `16x16` cells stacked vertically using Palette 3):
  - Rows `0..15`: Player Tank
  - Rows `16..31`: Mystery UFO
  - Rows `32..95`: 4 UFO `16x16` burst frames (core white/yellow/magenta shockwave -> dense outward spark cluster -> wide orange/red/magenta shrapnel -> sparse embers)
  - Rows `96..159`: 4 Tank `16x16` burst frames (white/green hull rupture -> green armor shards + yellow/orange fire -> red sparks + smoke -> dim smoke/embers)
- **VRAM / ROM footprint**:
  - VC83: 32 `8x8` tiles at indices `146..177` in `tiles.bin` (78 tiles remain free).
  - AC6502: `8 * 128 = 1,024` bytes appended to `ac6502_assets.inc` and uploaded at `VRAM_SPR_PAT + (84 * 32)` (`$CA80..$CE7F`, patterns `84, 88, .., 112`).

### 4. Mystery UFO Score Popup on Layer 0 Row 2
- **Choice**: Replace 1-byte `ufo_last_score` (which truncated `300`) with `ufo_score_idx` (`0..3` into `" 50"`, `"100"`, `"150"`, `"300"`) and `ufo_score_col` (`clamp((ufo_x >> 3), 1, 36)`).
- Draw the 3-character string on **Layer 0 Row 2** (`Y = 16..23`) upon UFO hit and overwrite those 3 cells with spaces when `ufo_score_timer` decrements to `0` (or when `ufo_clear_popup` is called on tank death, wave clear, Game Over, or Title exit).
- **Why Row 2**: Row 1 (`Y = 8..15`) holds the HUD score digits (`SCORE<1>`, `HI-SCORE`, `SCORE<2>`), while invaders never occupy `Y < 36` (`L2_LOGICAL_Y = 28`). Row 2 sits directly at the UFO's visual band with zero HUD or playfield overlap.

### 5. Gameplay Freeze & Unified `player_kill` Sequencing
- **Choice**:
  - Route `collision_invader_missiles_vs_player` and `@infiltration_game_over` (after zeroing `player_lives`) through `player_kill` (or a shared helper) so tank death consistently: sets `player_alive = 0` and `player_die_timer = 70`, decrements `player_lives` (when caused by missile) and calls `hud_update_lives`, clears all missiles (`missiles_init`), despawns/silences any UFO and popup, cancels any active UFO explosion, spawns the 4-sprite Tank burst, and triggers `sfx_play_tank_explosion`.
  - In `game_main_loop` (State 1): when `player_alive == 0`, skip `invaders_step_one`, `missiles_update`, `ufo_update`, `collisions_check_all`, and `@check_altitude`, running only `player_read_controls` (which ticks `player_die_timer`) and `explosions_update` until `player_die_timer == 0`.
  - In both `vc83/sound.s` and `ac6502/sound.s` `sound_tick`: gate `@check_march` on `lda player_die_timer / bne @check_music` (or `@done` on AC6502). Checking `player_die_timer != 0` rather than `player_alive == 0` pauses the march during actual tank explosions without breaking `tests/sound_test.c` (where `player_alive` defaults to `0` while `player_die_timer == 0`).

### 6. UFO Audio Fix & `sfx_play_ufo_explosion`
- **VC83 (`src/vc83/sound.s`)**:
  - In `sfx_stop_ufo`: set Voice 6 `V_LEFT_LVL = 0`, `V_RIGHT_LVL = 0`, and `V_VELOCITY = 0` *before* copying `timbre_march_data` into Timbre 1 (`$C0A0`), preventing Voice 6's release envelope from sounding through the bass-march timbre. (`sfx_start_ufo` already restores `V_LEFT_LVL = V_RIGHT_LVL = 55`.)
  - Add `sfx_play_ufo_explosion`: set `sfx_ufo_state = 2` with a ~45-tick countdown (keeping `timbre_ufo_data` in Timbre 1 while `sound_tick` sweeps Voice 6 `V_PITCH` downward and fades its level, then calls `sfx_stop_ufo` at `0` to restore `timbre_march_data`), and simultaneously trigger Voice 7 (Timbre 3) at a deeper mid-low pitch (`~90`, `sfx_explosion_timer = 45`) than the `NOTE_C4` invader hit.
- **AC6502 (`src/ac6502/sound.s`)**:
  - Mirror `sfx_ufo_state = 2` in `sound_tick`: sweep SID Voice 2 frequency downward with warble modulation across ~45 ticks before gating off Voice 2, while triggering SID Voice 3 noise at a sustained mid-deep rumble (`freq_hi = $07`, `AD = $0A`, `SR = $59`, `sfx_explosion_timer = 45`).

## Risks / Trade-offs

- **[VC83 Timbre 1 held during 45-tick UFO spiral suppresses invader march notes briefly]** -> Invader march already pauses while `sfx_ufo_state != 0` during normal UFO flight (`vc83/sound.s` line 327), so extending `sfx_ufo_state = 2` for the 0.75s crash spiral is seamless and restores Timbre 1 automatically when the spiral ends (or immediately if `sfx_stop_ufo` is called on tank death / wave end / ESC).
- **[AC6502 Slot 0 / Slot 1 shared between live entity and slot 3 of explosion]** -> `update_player_sprite` and `update_ufo_sprite` could overwrite Slot 0 / Slot 1 with `$F0` if called after `update_explosion_sprites`. Mitigation: run `explosions_update` after `ufo_update` / `player_read_controls`, or have `update_player_sprite` / `update_ufo_sprite` skip parking their slot when their corresponding explosion type (`exp_active == 2` or `1`) is active.
- **[UFO respawn while previous UFO explosion or score popup is still active]** -> `ufo_timer` resets to `900` frames (15s) on hit while the burst/popup lasts <= 60 frames (1s), so a new UFO cannot spawn before both finish.
