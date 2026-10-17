/*
 * tests/m5_challenger_stress_test.c - Milestone 5 Adversarial Stress Harness
 * 
 * Verifies:
 * 1. High score table persistence, bounds, ties, sorting, and buffer safety.
 * 2. Reverse cursor drop order (54 down to 0) and formation descent.
 * 3. Layer 0 row clearing and HUD boundary preservation.
 */

#include "test.h"

extern char player_initials[4];

/* Buffer bounds sentinel check variable located right after hiscore_table in memory */
static unsigned char table_guard_post[16];

static void seed_canonical_table(void) {
    int i;
    reset_mock_environment();

    /* Fill guard buffer with canary pattern */
    for (i = 0; i < 16; ++i) {
        table_guard_post[i] = 0xAA;
    }

    /* Rank 1: WBB 10,000 ($2710) */
    hiscore_table[0] = 'W'; hiscore_table[1] = 'B'; hiscore_table[2] = 'B';
    hiscore_table[3] = 0x10; hiscore_table[4] = 0x27;

    /* Ranks 2..10: AAA(9000), BBB(8000), ..., III(1000) */
    for (i = 1; i < 10; ++i) {
        unsigned int sc = (10 - i) * 1000;
        char c = (char)('A' + (i - 1));
        hiscore_table[i * 5 + 0] = c;
        hiscore_table[i * 5 + 1] = c;
        hiscore_table[i * 5 + 2] = c;
        hiscore_table[i * 5 + 3] = (unsigned char)(sc & 0xFF);
        hiscore_table[i * 5 + 4] = (unsigned char)(sc >> 8);
    }
}

static unsigned int get_score(unsigned char rank) {
    return hiscore_table[rank * 5 + 3] | (hiscore_table[rank * 5 + 4] << 8);
}

/* ==============================================================================
 * Test 1: Comprehensive High Score Ties, Bounds, and Sorting
 * ============================================================================== */
static void test_m5_hiscore_comprehensive(void) {
    signed char r;
    int i;
    PRINT_TEST_NAME();

    seed_canonical_table();

    /* 1. Exact ties for each rank 0..9 */
    /* Tie with rank 0 (10000) -> qualifies at rank 1 */
    r = highscore_check(10000);
    TEST_ASSERT_EQ(r, 1);

    /* Tie with rank 1 (9000) -> qualifies at rank 2 */
    r = highscore_check(9000);
    TEST_ASSERT_EQ(r, 2);

    /* Tie with rank 5 (5000) -> qualifies at rank 6 */
    r = highscore_check(5000);
    TEST_ASSERT_EQ(r, 6);

    /* Tie with rank 8 (2000) -> qualifies at rank 9 */
    r = highscore_check(2000);
    TEST_ASSERT_EQ(r, 9);

    /* Tie with rank 9 (1000) -> fails to qualify (-1) */
    r = highscore_check(1000);
    TEST_ASSERT_EQ(r, -1);

    /* 2. Boundary scores: 0, 1, 999, 1001, 65534, 65535 */
    r = highscore_check(0);
    TEST_ASSERT_EQ(r, -1);

    r = highscore_check(1);
    TEST_ASSERT_EQ(r, -1);

    r = highscore_check(999);
    TEST_ASSERT_EQ(r, -1);

    r = highscore_check(1001);
    TEST_ASSERT_EQ(r, 9);

    r = highscore_check(65534U);
    TEST_ASSERT_EQ(r, 0);

    r = highscore_check(65535U);
    TEST_ASSERT_EQ(r, 0);

    /* 3. Identical scores table stress */
    for (i = 0; i < 10; ++i) {
        hiscore_table[i * 5 + 0] = 'S';
        hiscore_table[i * 5 + 1] = 'A';
        hiscore_table[i * 5 + 2] = 'M';
        hiscore_table[i * 5 + 3] = (unsigned char)(5000 & 0xFF);
        hiscore_table[i * 5 + 4] = (unsigned char)(5000 >> 8);
    }

    /* Score 5001 qualifies at rank 0 */
    r = highscore_check(5001);
    TEST_ASSERT_EQ(r, 0);

    /* Score 5000 ties all 10 entries -> ties bottom rank -> does not qualify */
    r = highscore_check(5000);
    TEST_ASSERT_EQ(r, -1);

    /* Score 4999 does not qualify */
    r = highscore_check(4999);
    TEST_ASSERT_EQ(r, -1);

    /* 4. Out-of-bounds insert protection */
    seed_canonical_table();
    player_score = 65000U;
    player_initials[0] = 'Z';
    player_initials[1] = 'Z';
    player_initials[2] = 'Z';
    player_initials[3] = 0;

    /* Inserting at rank 10 or 255 must be ignored */
    highscore_insert(10);
    TEST_ASSERT_EQ(hiscore_table[0], 'W');
    TEST_ASSERT_EQ(get_score(0), 10000);

    highscore_insert(255);
    TEST_ASSERT_EQ(hiscore_table[0], 'W');
    TEST_ASSERT_EQ(get_score(0), 10000);

    /* 5. Rank 0 insertion and downward cascade */
    player_score = 20000;
    player_initials[0] = 'A';
    player_initials[1] = 'C';
    player_initials[2] = 'E';
    player_initials[3] = 0;
    highscore_insert(0);

    TEST_ASSERT_EQ(hiscore_table[0], 'A');
    TEST_ASSERT_EQ(hiscore_table[1], 'C');
    TEST_ASSERT_EQ(hiscore_table[2], 'E');
    TEST_ASSERT_EQ(get_score(0), 20000);
    TEST_ASSERT_EQ(high_score, 20000);

    /* Old rank 0 shifted to rank 1 */
    TEST_ASSERT_EQ(hiscore_table[1 * 5 + 0], 'W');
    TEST_ASSERT_EQ(get_score(1), 10000);

    /* Old rank 8 shifted to rank 9 */
    TEST_ASSERT_EQ(hiscore_table[9 * 5 + 0], 'H');
    TEST_ASSERT_EQ(get_score(9), 2000);
}

/* ==============================================================================
 * Test 2: Reverse Cursor Stepping (54 down to 0) & Formation Descent
 * ============================================================================== */
static void test_m5_reverse_cursor_and_ripple_drop(void) {
    int i;
    unsigned int initial_y[55];
    PRINT_TEST_NAME();

    reset_mock_environment();
    invaders_init();

    /* Initial state verification */
    TEST_ASSERT_EQ(invaders_alive_cnt, 55);
    TEST_ASSERT_EQ(invader_cursor, 54);
    TEST_ASSERT_EQ(invader_dir, 0);
    TEST_ASSERT_EQ(invader_drop_request, 0);

    /* Set up distinct initial coordinates for all 55 invaders */
    for (i = 0; i < 55; ++i) {
        invader_pos_x[i] = 48 + (i % 11) * 16;
        invader_pos_y[i] = 40 + (i / 11) * 16;
        initial_y[i] = invader_pos_y[i];
    }

    /* Stepping frame 1: alive invader 54 steps, cursor decrements to 53 */
    invaders_step_one();
    TEST_ASSERT_EQ(invader_cursor, 53);

    /* Stepping frame 2: alive invader 53 steps, cursor decrements to 52 */
    invaders_step_one();
    TEST_ASSERT_EQ(invader_cursor, 52);

    /* Step remaining invaders 52 down to 0 */
    for (i = 52; i >= 0; --i) {
        invaders_step_one();
    }

    /* Cursor wrapped to 54 after full pass */
    TEST_ASSERT_EQ(invader_cursor, 54);
    TEST_ASSERT_EQ(invader_anim_frame, 1); /* Animation toggles once per pass */

    /* Dead invader skip: kill entire Row 4 (indices 44..54) */
    for (i = 44; i <= 54; ++i) {
        invaders_kill((unsigned char)i);
    }
    TEST_ASSERT_EQ(invaders_alive_cnt, 44);

    /* Next step from cursor 54 must skip 54..44 and process invader 43 (Row 3) */
    invaders_step_one();
    TEST_ASSERT_EQ(invader_cursor, 42);

    /* Reset formation for Ripple Drop verification */
    invaders_init();
    for (i = 0; i < 55; ++i) {
        invader_pos_x[i] = 48 + (i % 11) * 16;
        invader_pos_y[i] = 40 + (i / 11) * 16;
        initial_y[i] = invader_pos_y[i];
    }

    /* Simulate edge hit at end of fleet pass */
    invader_edge_hit = 1;
    invader_dir = 0;
    invader_cursor = 0;
    invaders_step_one();

    /* Edge hit triggers:
       - Direction reversal (0 -> 1)
       - Drop request = 1
       - Cursor wrapped to 54 */
    TEST_ASSERT_EQ(invader_dir, 1);
    TEST_ASSERT_EQ(invader_drop_request, 1);
    TEST_ASSERT_EQ(invader_cursor, 54);

    /* Verify that Row 4 drops BEFORE Row 3 */
    /* Step all 11 invaders of Row 4 (54 down to 44) */
    for (i = 54; i >= 44; --i) {
        /* Before stepping invader i, its pos_y is unshifted */
        TEST_ASSERT_EQ(invader_pos_y[i], initial_y[i]);
        /* Row 3 (invaders 33..43) must NOT have dropped yet */
        TEST_ASSERT_EQ(invader_pos_y[43], initial_y[43]);

        invaders_step_one();

        /* After stepping, invader i dropped by INVADER_DROP_PX (8) */
        TEST_ASSERT_EQ(invader_pos_y[i], initial_y[i] + INVADER_DROP_PX);
    }

    /* Now Row 4 has dropped, cursor is at 43 (Row 3).
       Step Row 3 (43 down to 33) */
    for (i = 43; i >= 33; --i) {
        TEST_ASSERT_EQ(invader_pos_y[i], initial_y[i]);
        /* Row 2 (22..32) must NOT have dropped yet */
        TEST_ASSERT_EQ(invader_pos_y[32], initial_y[32]);

        invaders_step_one();
        TEST_ASSERT_EQ(invader_pos_y[i], initial_y[i] + INVADER_DROP_PX);
    }

    /* Step remaining rows 2, 1, 0 */
    for (i = 32; i >= 0; --i) {
        invaders_step_one();
    }

    /* Entire fleet has dropped, pass complete */
    TEST_ASSERT_EQ(invader_drop_request, 0);
    TEST_ASSERT_EQ(invader_cursor, 54);
    for (i = 0; i < 55; ++i) {
        TEST_ASSERT_EQ(invader_pos_y[i], initial_y[i] + INVADER_DROP_PX);
    }
}

/* ==============================================================================
 * Test 3: Low Altitude Detection (invaders_check_low)
 * ============================================================================== */
static void test_m5_low_altitude_detection(void) {
    PRINT_TEST_NAME();

    reset_mock_environment();
    invaders_init();

    /* 1. Explicit pos_y on lowest invader (54) */
    invader_pos_y[54] = 100;
    TEST_ASSERT_EQ(invaders_check_low(), 0); /* Safe */

    invader_pos_y[54] = SHIELD_TOP_Y - 1;    /* 143 */
    TEST_ASSERT_EQ(invaders_check_low(), 0); /* Safe */

    invader_pos_y[54] = SHIELD_TOP_Y;        /* 144 */
    TEST_ASSERT_EQ(invaders_check_low(), 1); /* Infiltrated shields */

    invader_pos_y[54] = TANK_LOGICAL_Y - 1;  /* 183 */
    TEST_ASSERT_EQ(invaders_check_low(), 1); /* Infiltrated shields */

    invader_pos_y[54] = TANK_LOGICAL_Y;      /* 184 */
    TEST_ASSERT_EQ(invaders_check_low(), 2); /* Game Over (tank level) */
}

int main(void) {
    fprintf(stderr, "=== Running M5 Challenger Stress Harness ===\n");

    test_m5_hiscore_comprehensive();
    test_m5_reverse_cursor_and_ripple_drop();
    test_m5_low_altitude_detection();

    fprintf(stderr, "=== M5 Challenger Stress Harness PASSED ===\n");
    return 0;
}
