/*
 * SPDX-License-Identifier: MIT
 * VC83 Invaders Test Suite Header
 * Based on vc83basic unit testing architecture
 */

#ifndef _TEST_H
#define _TEST_H

#include <assert.h>
#include <stdio.h>
#include <string.h>
#include <ctype.h>
#include <stddef.h>
#include <stdlib.h>

/* --- Game Configuration Constants (matching src/config.inc) --- */
#define INITIAL_LIVES           3
#define BONUS_LIFE_SCORE        1500
#define INVADERS_TOTAL          55
#define INVADERS_ROWS           5
#define INVADERS_COLS           11
#define INVADER_STEP_PX         3
#define INVADER_DROP_PX         8
#define INVADER_START_Y         36
#define WAVE_DROP_PX            8
#define MAX_WAVE_DROPS          5
#define LEVEL_INTRO_FRAMES      90
#define LEVEL_BANNER_ROW        12
#define MAX_INV_MISSILES        3
#define MAX_FIRE_RATE_TIERS     14
#define FIRE_TIER_SHOT_STEP     8
#define FIRE_TIER_RETRY_STEP    2

#define SCORE_SQUID             30
#define SCORE_CRAB              20
#define SCORE_OCTOPUS           10

#define TANK_MIN_X              16
#define TANK_MAX_X              288
#define TANK_SPEED              2
#define MISSILE_PLAYER_SPD      4
#define MISSILE_INV_SPD         2

#define TANK_LOGICAL_Y          184
#define UFO_LOGICAL_Y           12
#define SHIELD_TOP_Y            144
#define SHIELD_BOTTOM_Y         175

#define BANK_SHIELDS            0x81
#define BANK_TILERAM_2          0xA2
#define BANK_TILERAM_3          0xA3
#define BANK_VCSS               0xC0
#define BANK_VCGA               0xB0
#define BANK_KEYBOARD           0xE0

/* --- Assertion Macros --- */
void test_fail(const char *file, unsigned int line, const char *expr);
void test_fail_op(const char *file, unsigned int line, const char *expr,
                  long actual, long expected);
void test_assert_mem_eq(const char *file, unsigned int line,
                        const void *actual, const void *expected,
                        unsigned int length);

#define PRINT_TEST_NAME() fprintf(stderr, "%s:\n", __func__)

#define TEST_ASSERT(expr) do { \
    if (!(expr)) { \
        test_fail(__FILE__, __LINE__, #expr); \
    } \
} while (0)

#define TEST_ASSERT_OP(a, b, op) do { \
    if (!((a) op (b))) { \
        test_fail_op(__FILE__, __LINE__, #a " " #op " " #b, (long)(a), (long)(b)); \
    } \
} while (0)

#define TEST_ASSERT_EQ(a, b) TEST_ASSERT_OP(a, b, ==)
#define TEST_ASSERT_NE(a, b) TEST_ASSERT_OP(a, b, !=)
#define TEST_ASSERT_LT(a, b) TEST_ASSERT_OP(a, b, <)
#define TEST_ASSERT_LE(a, b) TEST_ASSERT_OP(a, b, <=)
#define TEST_ASSERT_GT(a, b) TEST_ASSERT_OP(a, b, >)
#define TEST_ASSERT_GE(a, b) TEST_ASSERT_OP(a, b, >=)

#define TEST_ASSERT_TRUE(x)  TEST_ASSERT(x)
#define TEST_ASSERT_FALSE(x) TEST_ASSERT(!(x))

#define TEST_ASSERT_MEM_EQ(a, b, length) \
    test_assert_mem_eq(__FILE__, __LINE__, (const void *)(a), (const void *)(b), (unsigned int)(length))

/* Aliases matching vc83basic conventions */
#define ASSERT_EQ(a, b) TEST_ASSERT_EQ(a, b)
#define ASSERT_NE(a, b) TEST_ASSERT_NE(a, b)
#define ASSERT_LT(a, b) TEST_ASSERT_LT(a, b)
#define ASSERT_LE(a, b) TEST_ASSERT_LE(a, b)
#define ASSERT_GT(a, b) TEST_ASSERT_GT(a, b)
#define ASSERT_GE(a, b) TEST_ASSERT_GE(a, b)
#define ASSERT_TRUE(x)  TEST_ASSERT_TRUE(x)
#define ASSERT_FALSE(x) TEST_ASSERT_FALSE(x)
#define ASSERT_MEMORY_EQ(a, b, len) TEST_ASSERT_MEM_EQ(a, b, len)

/* --- Zero Page Game State Variables --- */
extern unsigned char game_state;
#pragma zpsym ("game_state")
extern unsigned char current_wave;
#pragma zpsym ("current_wave")
extern unsigned char player_lives;
#pragma zpsym ("player_lives")
extern unsigned int player_score;
#pragma zpsym ("player_score")
extern unsigned int high_score;
#pragma zpsym ("high_score")
extern unsigned char bonus_life_awarded;
#pragma zpsym ("bonus_life_awarded")
extern unsigned int game_frame_cnt;
#pragma zpsym ("game_frame_cnt")

extern unsigned int player_x;
#pragma zpsym ("player_x")
extern unsigned int player_y;
#pragma zpsym ("player_y")
extern unsigned char player_alive;
#pragma zpsym ("player_alive")
extern unsigned char player_die_timer;
#pragma zpsym ("player_die_timer")

extern unsigned char p_missile_active;
#pragma zpsym ("p_missile_active")
extern unsigned int p_missile_x;
#pragma zpsym ("p_missile_x")
extern unsigned int p_missile_y;
#pragma zpsym ("p_missile_y")
extern unsigned char p_missile_tile;
#pragma zpsym ("p_missile_tile")
extern unsigned char p_missile_cooldown;
#pragma zpsym ("p_missile_cooldown")

extern unsigned char invaders_alive_cnt;
#pragma zpsym ("invaders_alive_cnt")
extern unsigned char invader_cursor;
#pragma zpsym ("invader_cursor")
extern unsigned char invader_dir;
#pragma zpsym ("invader_dir")
extern unsigned char invader_edge_hit;
#pragma zpsym ("invader_edge_hit")
extern unsigned int invader_origin_x;
#pragma zpsym ("invader_origin_x")
extern unsigned int invader_origin_y;
#pragma zpsym ("invader_origin_y")
extern unsigned char invader_anim_frame;
#pragma zpsym ("invader_anim_frame")
extern unsigned int invader_min_x;
#pragma zpsym ("invader_min_x")
extern unsigned int invader_max_x;
#pragma zpsym ("invader_max_x")
extern unsigned char invader_drop_request;
#pragma zpsym ("invader_drop_request")
extern unsigned char invader_step_timer;
#pragma zpsym ("invader_step_timer")

extern unsigned char im_active[3];
#pragma zpsym ("im_active")
extern unsigned int im_x[3];
#pragma zpsym ("im_x")
extern unsigned int im_y[3];
#pragma zpsym ("im_y")
extern unsigned char im_anim_frame[3];
#pragma zpsym ("im_anim_frame")
extern unsigned char im_type[3];
#pragma zpsym ("im_type")
extern unsigned char im_reload_timer;
#pragma zpsym ("im_reload_timer")

extern unsigned char ufo_active;
#pragma zpsym ("ufo_active")
extern unsigned int ufo_x;
#pragma zpsym ("ufo_x")
extern unsigned int ufo_y;
#pragma zpsym ("ufo_y")
extern unsigned char ufo_dir;
#pragma zpsym ("ufo_dir")
extern unsigned int ufo_timer;
#pragma zpsym ("ufo_timer")
extern unsigned char ufo_score_timer;
#pragma zpsym ("ufo_score_timer")
extern unsigned char ufo_last_score;
#pragma zpsym ("ufo_last_score")
extern unsigned char ufo_score_idx;
#pragma zpsym ("ufo_score_idx")
extern unsigned char ufo_score_col;
#pragma zpsym ("ufo_score_col")

extern unsigned char sound_march_tempo;
#pragma zpsym ("sound_march_tempo")
extern unsigned char sound_march_timer;
#pragma zpsym ("sound_march_timer")
extern unsigned char sound_march_idx;
#pragma zpsym ("sound_march_idx")
extern unsigned char sfx_laser_timer;
#pragma zpsym ("sfx_laser_timer")
extern unsigned char sfx_explosion_timer;
#pragma zpsym ("sfx_explosion_timer")
extern unsigned char sfx_ufo_state;
#pragma zpsym ("sfx_ufo_state")
extern unsigned char sfx_ufo_timer;
#pragma zpsym ("sfx_ufo_timer")

extern unsigned int shield_px_x;
#pragma zpsym ("shield_px_x")
extern unsigned int shield_px_y;
#pragma zpsym ("shield_px_y")
extern unsigned char crater_type;
#pragma zpsym ("crater_type")
extern unsigned char hit_target_type;
#pragma zpsym ("hit_target_type")
extern unsigned char hit_target_id;
#pragma zpsym ("hit_target_id")

extern unsigned char hiscore_rank;
#pragma zpsym ("hiscore_rank")
extern unsigned char hiscore_char_idx;
#pragma zpsym ("hiscore_char_idx")
extern unsigned char hiscore_cursor_char;
#pragma zpsym ("hiscore_cursor_char")
extern unsigned char title_blink_timer;
#pragma zpsym ("title_blink_timer")
extern unsigned char key_debounce[2];
#pragma zpsym ("key_debounce")
extern unsigned int current_level;
#pragma zpsym ("current_level")
extern unsigned char level_intro_timer;
#pragma zpsym ("level_intro_timer")
extern unsigned char num_players;
#pragma zpsym ("num_players")
extern unsigned char active_player;
#pragma zpsym ("active_player")
extern unsigned char hiscore_player_idx;
#pragma zpsym ("hiscore_player_idx")
extern unsigned char turn_banner_mode;
#pragma zpsym ("turn_banner_mode")

/* --- BSS Buffers --- */
extern char player_initials[4];
extern char dec_buffer[8];
extern unsigned char hiscore_table[50];
extern unsigned char invader_alive_grid[55];
extern unsigned char invader_pos_x[55];
extern unsigned char invader_pos_x_hi[55];
extern unsigned char invader_pos_y[55];
extern unsigned char crater_masks[32];
extern unsigned char str_lives[];
extern char str_ufo_popup[4];
extern char str_level_banner[24];
extern unsigned int p1_score;
extern unsigned int p2_score;
extern unsigned char exp_active;
extern unsigned char exp_x_lo[4];
extern signed char exp_x_hi[4];
extern unsigned char exp_y_lo[4];
extern signed char exp_y_hi[4];
extern unsigned char exp_timer[4];
extern unsigned char exp_frame[4];

/* --- Prototypes for Assembly Functions via C Wrappers --- */

/* Subsystem 1: Invaders Engine */
void invaders_init(void);
void invaders_step_one(void);
unsigned char invaders_check_low(void);
void invaders_kill(unsigned char invader_idx);

/* Subsystem 2: Collisions */
void collisions_check_all(void);
void collision_player_missile_vs_shields(void);
void collision_player_missile_vs_invaders(void);
void collision_player_missile_vs_ufo(void);
void collision_invader_missiles_vs_shields(void);
void collision_invader_missiles_vs_player(void);
void collision_missile_vs_missile(void);

/* Subsystem 3: Shields */
void shields_init(void);
unsigned char shield_check_collision(unsigned int x, unsigned int y);
void shield_erode_crater(unsigned int x, unsigned int y, unsigned char type);
void shield_erode_low_invaders(void);

/* Subsystem 4 & 5: High Score & File I/O */
void highscore_init(void);
void highscore_load(void);
void highscore_save(void);
signed char highscore_check(unsigned int score);
void highscore_insert(unsigned char rank);
void game_start_new(void);
void game_start_playing(void);
void game_step_playing(void);
void game_next_wave(void);

/* Subsystem 6: Sound */
void sound_init(void);
void sound_tick(void);
void sfx_play_march(void);
void sfx_play_laser(void);
void sfx_start_ufo(void);
void sfx_stop_ufo(void);
void sfx_play_ufo_explosion(void);
void sfx_play_invader_explosion(void);
void sfx_play_tank_explosion(void);

/* Missiles and UFO */
void missiles_init(void);
void player_missile_fire(void);
void missiles_update(void);
void ufo_init(void);
void ufo_update(void);
void ufo_clear_popup(void);

/* Player Tank */
void player_init(void);
void player_move_left(void);
void player_move_right(void);
void player_kill(void);

/* Graphics and Sprites */
void graphics_init(void);
void graphics_hide_gameplay(void);
void update_player_sprite(void);
void update_ufo_sprite(void);
void update_missile_sprites(void);
void update_explosion_sprites(void);
void explosions_init(void);
void explosions_spawn_ufo(void);
void explosions_spawn_tank(void);
void explosions_update(void);

/* Title Screen & HUD */
void title_screen_init(void);
void title_screen_update(void);
void hud_update_lives(void);
void hud_update_score(void);
void level_banner_show(void);
void level_banner_clear(void);
void initials_screen_init(void);
void initials_screen_update(void);
void game_hiscore_continue(void);
unsigned char hal_read_input(void);

/* Test Harness & Mock Helpers */
void install_os_stubs(void);
void reset_mock_environment(void);

#endif /* _TEST_H */
