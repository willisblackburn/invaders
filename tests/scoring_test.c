/*
 * tests/scoring_test.c - Subsystem 4: Scoring, Bonus Life, and Wave Progression
 * Tests:
 * - Invader row point awards (10 / 20 / 30 pts)
 * - Mystery UFO point awards (50 / 100 / 150 / 300 pts)
 * - 1,500-point bonus life award (awarded once and only once)
 * - Wave progression and reset upon clearing all 55 invaders
 * - Starting altitude drops down to just above shields (Y=76) and clamps there
 */

#include "test.h"

void game_next_wave(void);
void score_add_points(unsigned int points);

static void setup_scoring(void) {
    reset_mock_environment();
    invaders_init();
    player_score = 0;
    player_lives = INITIAL_LIVES;
    bonus_life_awarded = 0;
    current_wave = 0;
    current_level = 1;
}

static void test_initial_scoring_state(void) {
    PRINT_TEST_NAME();

    setup_scoring();

    TEST_ASSERT_EQ(player_score, 0);
    TEST_ASSERT_EQ(player_lives, INITIAL_LIVES);
    TEST_ASSERT_EQ(bonus_life_awarded, 0);
    TEST_ASSERT_EQ(current_wave, 0);
}

static void test_invader_row_point_awards(void) {
    PRINT_TEST_NAME();

    setup_scoring();

    /* Row 0 (Top Squid): 30 pts */
    invader_pos_x[5] = 50;
    invader_pos_y[5] = 50;
    p_missile_active = 1;
    p_missile_x = 54;
    p_missile_y = 52;
    collision_player_missile_vs_invaders();
    TEST_ASSERT_EQ(player_score, SCORE_SQUID);

    /* Row 1 (Middle Crab): 20 pts */
    invader_pos_x[15] = 60;
    invader_pos_y[15] = 70;
    p_missile_active = 1;
    p_missile_x = 64;
    p_missile_y = 72;
    collision_player_missile_vs_invaders();
    TEST_ASSERT_EQ(player_score, SCORE_SQUID + SCORE_CRAB);

    /* Row 4 (Bottom Octopus): 10 pts */
    invader_pos_x[45] = 70;
    invader_pos_y[45] = 90;
    p_missile_active = 1;
    p_missile_x = 74;
    p_missile_y = 92;
    collision_player_missile_vs_invaders();
    TEST_ASSERT_EQ(player_score, SCORE_SQUID + SCORE_CRAB + SCORE_OCTOPUS);
}

static void test_ufo_mystery_scoring(void) {
    PRINT_TEST_NAME();

    setup_scoring();

    ufo_active = 1;
    ufo_x = 100;
    ufo_y = UFO_LOGICAL_Y;

    p_missile_active = 1;
    p_missile_x = 104;
    p_missile_y = UFO_LOGICAL_Y + 4;

    collision_player_missile_vs_ufo();

    /* UFO awards 50, 100, 150, or 300 points */
    TEST_ASSERT(player_score == 50 || player_score == 100 ||
                player_score == 150 || player_score == 300);
}

static void test_bonus_life_awarded_at_1500(void) {
    PRINT_TEST_NAME();

    setup_scoring();

    /* Score just below threshold */
    player_score = 1480;
    bonus_life_awarded = 0;
    player_lives = 3;

    /* Add 30 points to cross 1,500 threshold */
    score_add_points(30);

    TEST_ASSERT_EQ(player_score, 1510);
    TEST_ASSERT_EQ(player_lives, 4);
    TEST_ASSERT_EQ(bonus_life_awarded, 1);

    /* Further points must not award additional lives */
    score_add_points(1500);

    TEST_ASSERT_EQ(player_score, 3010);
    TEST_ASSERT_EQ(player_lives, 4);
    TEST_ASSERT_EQ(bonus_life_awarded, 1);
}

static void test_wave_progression(void) {
    int i;
    unsigned int initial_y;
    PRINT_TEST_NAME();

    setup_scoring();
    current_wave = 0;
    initial_y = 36;
    invader_origin_y = initial_y;

    /* Kill all 55 invaders */
    for (i = 0; i < 55; ++i) {
        invaders_kill(i);
    }

    /* Advance wave via genuine assembly routine */
    player_x = 240;
    game_next_wave();

    TEST_ASSERT_EQ(current_level, 2);
    TEST_ASSERT_EQ(current_wave, 1);
    TEST_ASSERT_EQ(invaders_alive_cnt, 55);
    TEST_ASSERT_EQ(invader_origin_y, initial_y + WAVE_DROP_PX);
    TEST_ASSERT_EQ(player_x, 152);
}

static void test_wave_descent_and_clamp_above_shields(void) {
    unsigned int expected_level;
    PRINT_TEST_NAME();

    reset_mock_environment();
    game_start_new();

    TEST_ASSERT_EQ(current_level, 1);
    TEST_ASSERT_EQ(current_wave, 0);
    TEST_ASSERT_EQ(invader_origin_y, 36);
    TEST_ASSERT_EQ(invader_pos_y[54], 100);
    TEST_ASSERT_EQ(invaders_check_low(), 0);

    /* Levels 2..6 descend by 8px each level down to Y = 76 (Row 4 = 140..147, 4px above shields) */
    for (expected_level = 2; expected_level <= 6; ++expected_level) {
        player_x = TANK_MIN_X;
        game_next_wave();
        TEST_ASSERT_EQ(current_level, expected_level);
        TEST_ASSERT_EQ(current_wave, expected_level - 1);
        TEST_ASSERT_EQ(invader_origin_y, 36 + (expected_level - 1) * WAVE_DROP_PX);
        TEST_ASSERT_EQ(invader_pos_y[54], invader_origin_y + 64);
        TEST_ASSERT_EQ(invaders_check_low(), 0);
        TEST_ASSERT_EQ(player_x, 152);
    }
    TEST_ASSERT_EQ(invader_origin_y, 76);
    TEST_ASSERT_EQ(invader_pos_y[54], 140);

    /* Levels 7..12 remain clamped at Y = 76 without wrapping back to 36 */
    for (expected_level = 7; expected_level <= 12; ++expected_level) {
        game_next_wave();
        TEST_ASSERT_EQ(current_level, expected_level);
        TEST_ASSERT_EQ(current_wave, expected_level - 1);
        TEST_ASSERT_EQ(invader_origin_y, 76);
        TEST_ASSERT_EQ(invader_pos_y[54], 140);
        TEST_ASSERT_EQ(invaders_check_low(), 0);
    }
}

static void test_level_intro_countdown_level1(void) {
    volatile unsigned char *kbd_right = (volatile unsigned char *)0xD08C;
    volatile unsigned char *kbd_space = (volatile unsigned char *)0xD08B;
    unsigned char frame;
    PRINT_TEST_NAME();

    reset_mock_environment();
    game_start_playing();

    TEST_ASSERT_EQ(game_state, 1);
    TEST_ASSERT_EQ(current_level, 1);
    TEST_ASSERT_EQ(current_wave, 0);
    TEST_ASSERT_EQ(level_intro_timer, LEVEL_INTRO_FRAMES);
    TEST_ASSERT_EQ(strcmp(str_level_banner, "LEVEL 1"), 0);
    TEST_ASSERT_EQ(player_x, 152);
    TEST_ASSERT_EQ(invader_cursor, 54);
    TEST_ASSERT_EQ(ufo_timer, 600);

    /* Hold Right + Fire across frames 1..89: banner stays up and playfield stays frozen */
    *kbd_right = 0x04;
    *kbd_space = 0x20;
    for (frame = 1; frame < LEVEL_INTRO_FRAMES; ++frame) {
        game_step_playing();
        TEST_ASSERT_EQ(level_intro_timer, LEVEL_INTRO_FRAMES - frame);
        TEST_ASSERT_EQ(strcmp(str_level_banner, "LEVEL 1"), 0);
        TEST_ASSERT_EQ(player_x, 152);
        TEST_ASSERT_EQ(p_missile_active, 0);
        TEST_ASSERT_EQ(im_reload_timer, 40);
        TEST_ASSERT_EQ(invader_cursor, 54);
        TEST_ASSERT_EQ(ufo_timer, 600);
    }

    /* Frame 90: timer reaches 0 and clears banner while holding starting state through this frame */
    game_step_playing();
    TEST_ASSERT_EQ(level_intro_timer, 0);
    TEST_ASSERT_EQ(str_level_banner[0], '\0');
    TEST_ASSERT_EQ(player_x, 152);
    TEST_ASSERT_EQ(p_missile_active, 0);
    TEST_ASSERT_EQ(im_reload_timer, 40);
    TEST_ASSERT_EQ(invader_cursor, 54);
    TEST_ASSERT_EQ(ufo_timer, 600);

    /* Frame 91: active gameplay begins immediately */
    game_step_playing();
    TEST_ASSERT_EQ(player_x, 152 + TANK_SPEED);
    TEST_ASSERT_EQ(p_missile_active, 1);
    TEST_ASSERT_EQ(im_reload_timer, 39);
    TEST_ASSERT_EQ(invader_cursor, 53);
    TEST_ASSERT_EQ(ufo_timer, 599);

    *kbd_right = 0;
    *kbd_space = 0;
}

static void test_level_intro_wave_transition_and_formatting(void) {
    volatile unsigned char *kbd_left = (volatile unsigned char *)0xD08C;
    unsigned char i;
    PRINT_TEST_NAME();

    reset_mock_environment();
    game_start_new();
    game_state = 1;

    /* Displace tank, arm transient projectiles/UFO, and clear all 55 invaders */
    player_x = 240;
    p_missile_active = 1;
    p_missile_y = 80;
    im_active[0] = 1;
    im_y[0] = 90;
    ufo_active = 1;
    for (i = 0; i < INVADERS_TOTAL; ++i) {
        invaders_kill(i);
    }

    /* Active play step detects wave clear and transitions into Level 2 intro */
    game_step_playing();
    TEST_ASSERT_EQ(current_level, 2);
    TEST_ASSERT_EQ(current_wave, 1);
    TEST_ASSERT_EQ(player_x, 152);
    TEST_ASSERT_EQ(p_missile_active, 0);
    TEST_ASSERT_EQ(im_active[0], 0);
    TEST_ASSERT_EQ(ufo_active, 0);
    TEST_ASSERT_EQ(invaders_alive_cnt, INVADERS_TOTAL);
    TEST_ASSERT_EQ(level_intro_timer, LEVEL_INTRO_FRAMES);
    TEST_ASSERT_EQ(strcmp(str_level_banner, "LEVEL 2"), 0);

    *kbd_left = 0x01;
    for (i = 1; i < LEVEL_INTRO_FRAMES; ++i) {
        game_step_playing();
        TEST_ASSERT_EQ(player_x, 152);
    }
    TEST_ASSERT_EQ(level_intro_timer, 1);
    TEST_ASSERT_EQ(strcmp(str_level_banner, "LEVEL 2"), 0);

    /* Frame 90 clears banner; frame 91 moves tank left */
    game_step_playing();
    TEST_ASSERT_EQ(level_intro_timer, 0);
    TEST_ASSERT_EQ(str_level_banner[0], '\0');
    TEST_ASSERT_EQ(player_x, 152);

    game_step_playing();
    TEST_ASSERT_EQ(player_x, 152 - TANK_SPEED);
    *kbd_left = 0;

    /* Multi-digit and saturating level banner formatting */
    current_level = 9;
    game_next_wave();
    TEST_ASSERT_EQ(current_level, 10);
    TEST_ASSERT_EQ(strcmp(str_level_banner, "LEVEL 10"), 0);

    current_level = 99;
    game_next_wave();
    TEST_ASSERT_EQ(current_level, 100);
    TEST_ASSERT_EQ(strcmp(str_level_banner, "LEVEL 100"), 0);

    current_level = 65534U;
    game_next_wave();
    TEST_ASSERT_EQ(current_level, 65535U);
    TEST_ASSERT_EQ(strcmp(str_level_banner, "LEVEL 65535"), 0);

    game_next_wave();
    TEST_ASSERT_EQ(current_level, 65535U);
    TEST_ASSERT_EQ(strcmp(str_level_banner, "LEVEL 65535"), 0);
}

static void test_level_intro_esc_abort(void) {
    volatile unsigned char *kbd_esc = (volatile unsigned char *)0xD086;
    unsigned char i;
    PRINT_TEST_NAME();

    reset_mock_environment();
    game_start_playing();

    for (i = 0; i < 10; ++i) {
        game_step_playing();
    }
    TEST_ASSERT_EQ(game_state, 1);
    TEST_ASSERT_EQ(level_intro_timer, LEVEL_INTRO_FRAMES - 10);
    TEST_ASSERT_EQ(strcmp(str_level_banner, "LEVEL 1"), 0);

    /* Pressing ESC during intro immediately clears banner/timer and returns to Title */
    *kbd_esc = 0x02;
    game_step_playing();
    TEST_ASSERT_EQ(game_state, 0);
    TEST_ASSERT_EQ(level_intro_timer, 0);
    TEST_ASSERT_EQ(str_level_banner[0], '\0');

    *kbd_esc = 0;
}

static void test_invader_fire_rate_baseline_levels_1_to_6(void) {
    unsigned char wave;
    unsigned char row;
    PRINT_TEST_NAME();

    for (wave = 0; wave <= MAX_WAVE_DROPS; ++wave) {
        reset_mock_environment();
        game_start_new();
        current_wave = wave;
        missiles_init();
        TEST_ASSERT_EQ(im_reload_timer, 40);

        /* Full 55-invader post-shot reload = 110 frames */
        im_reload_timer = 0;
        game_frame_cnt = 0;
        missiles_update();
        TEST_ASSERT_EQ(im_active[0], 1);
        TEST_ASSERT_EQ(im_reload_timer, 110);

        /* Floor reload when <= 15 invaders alive = 30 frames */
        invaders_alive_cnt = 10;
        im_reload_timer = 0;
        game_frame_cnt = 1;
        missiles_update();
        TEST_ASSERT_EQ(im_active[1], 1);
        TEST_ASSERT_EQ(im_reload_timer, 30);

        /* All 3 missile slots busy reload = 30 frames */
        im_active[2] = 1;
        im_y[2] = 60;
        im_reload_timer = 0;
        missiles_update();
        TEST_ASSERT_EQ(im_reload_timer, 30);

        /* Empty column retry reload = 15 frames */
        im_active[0] = 0;
        for (row = 0; row < INVADERS_ROWS; ++row) {
            invader_alive_grid[row * INVADERS_COLS + 2] = 0;
        }
        im_reload_timer = 0;
        game_frame_cnt = 2;
        missiles_update();
        TEST_ASSERT_EQ(im_active[0], 0);
        TEST_ASSERT_EQ(im_reload_timer, 15);
    }
}

static void test_invader_fire_rate_progression_levels_7_plus(void) {
    unsigned char wave;
    unsigned char tier;
    unsigned char prev_shot_reload;
    unsigned char expected_init;
    unsigned char expected_shot;
    unsigned char expected_floor;
    unsigned char expected_retry;
    unsigned char row;
    PRINT_TEST_NAME();

    prev_shot_reload = 110;
    for (wave = MAX_WAVE_DROPS + 1; wave <= MAX_WAVE_DROPS + MAX_FIRE_RATE_TIERS; ++wave) {
        tier = wave - MAX_WAVE_DROPS;
        expected_init = (40 > tier * FIRE_TIER_SHOT_STEP) ? (40 - tier * FIRE_TIER_SHOT_STEP) : 0;
        expected_shot = (110 > tier * FIRE_TIER_SHOT_STEP) ? (110 - tier * FIRE_TIER_SHOT_STEP) : 0;
        expected_floor = (30 > tier * FIRE_TIER_SHOT_STEP) ? (30 - tier * FIRE_TIER_SHOT_STEP) : 0;
        expected_retry = (15 > tier * FIRE_TIER_RETRY_STEP) ? (15 - tier * FIRE_TIER_RETRY_STEP) : 0;

        reset_mock_environment();
        game_start_new();
        current_wave = wave;
        missiles_init();
        TEST_ASSERT_EQ(im_reload_timer, expected_init);

        /* Post-shot reload at 55 alive strictly decreases every level from 7..20 */
        im_reload_timer = 0;
        game_frame_cnt = 0;
        missiles_update();
        TEST_ASSERT_EQ(im_active[0], 1);
        TEST_ASSERT_EQ(im_reload_timer, expected_shot);
        TEST_ASSERT_LT(im_reload_timer, prev_shot_reload);
        prev_shot_reload = im_reload_timer;

        /* Floor reload at <= 15 alive */
        invaders_alive_cnt = 10;
        im_reload_timer = 0;
        game_frame_cnt = 1;
        missiles_update();
        TEST_ASSERT_EQ(im_active[1], 1);
        TEST_ASSERT_EQ(im_reload_timer, expected_floor);

        /* Slot-full reload */
        im_active[2] = 1;
        im_y[2] = 60;
        im_reload_timer = 0;
        missiles_update();
        TEST_ASSERT_EQ(im_reload_timer, expected_floor);

        /* Empty-column retry reload */
        im_active[0] = 0;
        for (row = 0; row < INVADERS_ROWS; ++row) {
            invader_alive_grid[row * INVADERS_COLS + 3] = 0;
        }
        im_reload_timer = 0;
        game_frame_cnt = 3;
        missiles_update();
        TEST_ASSERT_EQ(im_active[0], 0);
        TEST_ASSERT_EQ(im_reload_timer, expected_retry);
    }
    TEST_ASSERT_EQ(prev_shot_reload, 0);
}

static void test_invader_fire_rate_max_saturation_three_missiles(void) {
    unsigned char step;
    unsigned char active_count;
    PRINT_TEST_NAME();

    reset_mock_environment();
    game_start_new();
    current_wave = MAX_WAVE_DROPS + MAX_FIRE_RATE_TIERS; /* Wave 19 = Level 20 */
    current_level = 20;
    missiles_init();
    TEST_ASSERT_EQ(im_reload_timer, 0);

    /* Three consecutive frames saturate all 3 hardware missile slots */
    game_frame_cnt = 0;
    missiles_update();
    TEST_ASSERT_EQ(im_active[0] + im_active[1] + im_active[2], 1);
    TEST_ASSERT_EQ(im_reload_timer, 0);

    game_frame_cnt = 1;
    missiles_update();
    TEST_ASSERT_EQ(im_active[0] + im_active[1] + im_active[2], 2);
    TEST_ASSERT_EQ(im_reload_timer, 0);

    game_frame_cnt = 2;
    missiles_update();
    TEST_ASSERT_EQ(im_active[0] + im_active[1] + im_active[2], MAX_INV_MISSILES);
    TEST_ASSERT_EQ(im_reload_timer, 0);

    /* Across 100 frames (including offscreen despawns and collision removals), 3 slots stay saturated */
    for (step = 0; step < 100; ++step) {
        if (step == 25) {
            im_active[1] = 0; /* Simulate collision removal */
        }
        ++game_frame_cnt;
        missiles_update();
        active_count = im_active[0] + im_active[1] + im_active[2];
        TEST_ASSERT_EQ(active_count, MAX_INV_MISSILES);
        TEST_ASSERT_EQ(im_reload_timer, 0);
    }

    /* Saturated wave 255 remains clamped cleanly at 0 reload and 3 concurrent missiles */
    current_wave = 255;
    missiles_init();
    TEST_ASSERT_EQ(im_reload_timer, 0);
    for (step = 0; step < 5; ++step) {
        game_frame_cnt = step;
        missiles_update();
        active_count = im_active[0] + im_active[1] + im_active[2];
        TEST_ASSERT_LE(active_count, MAX_INV_MISSILES);
    }
    TEST_ASSERT_EQ(im_active[0] + im_active[1] + im_active[2], MAX_INV_MISSILES);
}

int main(void) {
    fprintf(stderr, "=== Running Subsystem 4: Scoring Tests ===\n");

    test_initial_scoring_state();
    test_invader_row_point_awards();
    test_ufo_mystery_scoring();
    test_bonus_life_awarded_at_1500();
    test_wave_progression();
    test_wave_descent_and_clamp_above_shields();
    test_level_intro_countdown_level1();
    test_level_intro_wave_transition_and_formatting();
    test_level_intro_esc_abort();
    test_invader_fire_rate_baseline_levels_1_to_6();
    test_invader_fire_rate_progression_levels_7_plus();
    test_invader_fire_rate_max_saturation_three_missiles();

    fprintf(stderr, "=== Subsystem 4: Scoring Tests Complete ===\n");
    return 0;
}
