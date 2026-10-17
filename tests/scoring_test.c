/*
 * tests/scoring_test.c - Subsystem 4: Scoring, Bonus Life, and Wave Progression
 * Tests:
 * - Invader row point awards (10 / 20 / 30 pts)
 * - Mystery UFO point awards (50 / 100 / 150 / 300 pts)
 * - 1,500-point bonus life award (awarded once and only once)
 * - Wave progression and reset upon clearing all 55 invaders
 * - Starting altitude drops and wrap-around after 5 waves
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
    game_next_wave();

    TEST_ASSERT_EQ(current_wave, 1);
    TEST_ASSERT_EQ(invaders_alive_cnt, 55);
    TEST_ASSERT_EQ(invader_origin_y, initial_y + WAVE_DROP_PX);
}

static void test_wave_wrap_after_5_waves(void) {
    PRINT_TEST_NAME();

    setup_scoring();
    current_wave = 4; /* 5th wave (0-indexed) */

    /* Advance to 6th wave via assembly routine */
    game_next_wave();

    TEST_ASSERT_EQ(current_wave, 0);
    TEST_ASSERT_EQ(invader_origin_y, 36);
}

int main(void) {
    fprintf(stderr, "=== Running Subsystem 4: Scoring Tests ===\n");

    test_initial_scoring_state();
    test_invader_row_point_awards();
    test_ufo_mystery_scoring();
    test_bonus_life_awarded_at_1500();
    test_wave_progression();
    test_wave_wrap_after_5_waves();

    fprintf(stderr, "=== Subsystem 4: Scoring Tests Complete ===\n");
    return 0;
}
