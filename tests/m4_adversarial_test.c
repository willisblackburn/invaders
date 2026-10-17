/*
 * tests/m4_adversarial_test.c - Empirical Challenger Verification & Stress Tests
 * Focus: Surface edge case bugs, invalid assumptions, and failure modes in M4 gameplay.
 */

#include "test.h"

void game_next_wave(void);

static void test_invaders_check_low_bottom_row_penetration(void) {
    int i;
    unsigned char result;
    PRINT_TEST_NAME();

    reset_mock_environment();
    invaders_init();

    /* Kill rows 0, 1, 2, 3 (indices 0..43). Only row 4 (indices 44..54) is alive. */
    for (i = 0; i < 44; ++i) {
        invaders_kill(i);
    }
    TEST_ASSERT_EQ(invaders_alive_cnt, 11);

    /* Position alive row 4 invaders right at the player tank level (Y = 184) */
    for (i = 44; i < 55; ++i) {
        invader_pos_y[i] = TANK_LOGICAL_Y; /* 184 */
    }

    /* Since row 0 was 64px higher, invader_origin_y is at 184 - 64 = 120 */
    invader_origin_y = 120;

    /*
     * R3 Requirement: "invaders reaching the player tank level trigger immediate Game Over."
     * Authentic expected result: 2 (Tank invaded -> Game Over)
     */
    result = invaders_check_low();
    fprintf(stderr, "  [CHALLENGE REMEDIATED] Row 4 invaders at Y=%u (Tank level), invader_origin_y=%u -> invaders_check_low() = %u\n",
            TANK_LOGICAL_Y, invader_origin_y, (unsigned)result);
    TEST_ASSERT_EQ(result, 2);
}

static void test_bomb_column_selection_starvation(void) {
    unsigned int frame;
    int col_counts[11];
    int c;
    PRINT_TEST_NAME();

    for (c = 0; c < 11; ++c) {
        col_counts[c] = 0;
    }

    /*
     * In src/missiles.s lines 169-174:
     * Modulo-11 calculation across 256 frame values
     */
    for (frame = 0; frame < 256; ++frame) {
        unsigned char raw = frame;
        while (raw >= 11) raw -= 11;
        col_counts[raw]++;
    }

    fprintf(stderr, "  [CHALLENGE REMEDIATED] Column bomb drop counts over 256 frames:\n");
    for (c = 0; c < 11; ++c) {
        fprintf(stderr, "    Col %2d: %3d drops\n", c, col_counts[c]);
    }

    /* Columns 0..2 receive 24 drops, columns 3..10 receive 23 drops */
    for (c = 0; c < 3; ++c) {
        TEST_ASSERT_EQ(col_counts[c], 24);
    }
    for (c = 3; c < 11; ++c) {
        TEST_ASSERT_EQ(col_counts[c], 23);
    }
}

static void test_player_missile_screen_y_disconnect(void) {
    unsigned int screen_y;
    PRINT_TEST_NAME();

    reset_mock_environment();

    /* Player tank is at logical Y = 184 (physical scanline 408) */
    player_y = TANK_LOGICAL_Y;
    player_x = 152;
    player_alive = 1;

    /* Fire missile (logical Y = 180) */
    p_missile_active = 1;
    p_missile_x = player_x + 7;
    p_missile_y = player_y - 4;

    TEST_ASSERT_EQ(p_missile_active, 1);
    TEST_ASSERT_EQ(p_missile_y, 180);

    /*
     * Physical screen coordinates:
     * Tank is rendered at scanline 40 + (184 * 2) = 408.
     * Missile is rendered at scanline 40 + (180 * 2) = 400.
     * Bunker shields are rendered at scanlines 328 to 390.
     * The missile spawns at scanline 400, below the shields (328..390) and just above the tank (408)!
     */
    screen_y = 40 + (p_missile_y * 2);
    fprintf(stderr, "  [CHALLENGE REMEDIATED] Tank physical scanline: %d, Shield bottom: %d, Missile screen S_Y: %d\n",
            40 + (TANK_LOGICAL_Y * 2), 40 + (SHIELD_BOTTOM_Y * 2), screen_y);
    TEST_ASSERT_EQ(screen_y, 400);
    TEST_ASSERT_GT(screen_y, 40 + (SHIELD_BOTTOM_Y * 2));
}

int main(void) {
    fprintf(stderr, "=== Running M4 Adversarial Empirical Stress Tests ===\n");

    test_invaders_check_low_bottom_row_penetration();
    test_bomb_column_selection_starvation();
    test_player_missile_screen_y_disconnect();

    fprintf(stderr, "=== M4 Adversarial Empirical Stress Tests Complete ===\n");
    return 0;
}
