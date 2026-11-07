/*
 * tests/invaders_engine_test.c - Subsystem 1: Invaders Formation & Stepping Engine
 * Tests one-by-one stepping cursor, skipping dead invaders, edge detection,
 * direction reversal, 8px descent, low-altitude detection, and invader kill logic.
 */

#include "test.h"

static void set_formation_origin_y(unsigned int origin_y) {
    int i;
    invader_origin_y = origin_y;
    for (i = 0; i < 55; ++i) {
        invader_pos_x[i] = 74 + (i % 11) * 16;
        invader_pos_y[i] = (unsigned char)(origin_y + (i / 11) * 16);
    }
}

static void setup_test_formation(void) {
    reset_mock_environment();
    invaders_init();
    invader_origin_x = 40;
    invader_dir = 0;
    invader_edge_hit = 0;
    invader_cursor = INVADERS_TOTAL - 1; /* 54: reverse order */
    invader_anim_frame = 0;
    set_formation_origin_y(30);
}

static void test_invaders_init(void) {
    int i;
    PRINT_TEST_NAME();

    setup_test_formation();

    TEST_ASSERT_EQ(invaders_alive_cnt, 55);
    TEST_ASSERT_EQ(invader_cursor, 54);
    TEST_ASSERT_EQ(invader_dir, 0);
    TEST_ASSERT_EQ(invader_edge_hit, 0);
    TEST_ASSERT_EQ(invader_anim_frame, 0);

    for (i = 0; i < 55; ++i) {
        TEST_ASSERT_EQ(invader_alive_grid[i], 1);
    }
}

static void test_invaders_kill(void) {
    PRINT_TEST_NAME();

    setup_test_formation();

    /* Kill first invader */
    invaders_kill(0);
    TEST_ASSERT_EQ(invader_alive_grid[0], 0);
    TEST_ASSERT_EQ(invaders_alive_cnt, 54);

    /* Kill last invader */
    invaders_kill(54);
    TEST_ASSERT_EQ(invader_alive_grid[54], 0);
    TEST_ASSERT_EQ(invaders_alive_cnt, 53);

    /* Kill middle invader */
    invaders_kill(27);
    TEST_ASSERT_EQ(invader_alive_grid[27], 0);
    TEST_ASSERT_EQ(invaders_alive_cnt, 52);

    /* Verify untouched invaders remain alive */
    TEST_ASSERT_EQ(invader_alive_grid[1], 1);
    TEST_ASSERT_EQ(invader_alive_grid[26], 1);
    TEST_ASSERT_EQ(invader_alive_grid[28], 1);
    TEST_ASSERT_EQ(invader_alive_grid[53], 1);
}

static void test_invaders_step_one_cursor_advance(void) {
    unsigned char initial_frame;
    PRINT_TEST_NAME();

    setup_test_formation();
    initial_frame = invader_anim_frame;

    invaders_step_one();

    /* In reverse order, stepping invader 54 decrements cursor to 53 */
    TEST_ASSERT_EQ(invader_cursor, 53);
    /* Animation frame does NOT toggle on a single step; only once per fleet pass on wrap */
    TEST_ASSERT_EQ(invader_anim_frame, initial_frame);
}

static void test_invaders_skip_dead(void) {
    PRINT_TEST_NAME();

    setup_test_formation();

    /* Kill invaders 54, 53, 52 (first 3 in reverse order) */
    invaders_kill(54);
    invaders_kill(53);
    invaders_kill(52);

    invader_cursor = 54;
    invaders_step_one();

    /* Stepping cursor skips 54, 53, 52 and processes 51, decrementing cursor to 50 */
    TEST_ASSERT_EQ(invader_cursor, 50);
}

static void test_invaders_edge_hit_and_reversal(void) {
    unsigned int orig_y;
    PRINT_TEST_NAME();

    setup_test_formation();
    orig_y = invader_origin_y;

    /* Simulate edge touched */
    invader_edge_hit = 1;
    invader_dir = 0;        /* Moving right */
    invader_cursor = 0;     /* At the end of the reverse formation pass (Row 0) */

    invaders_step_one();

    /* Once fleet cycle completes, edge hit should trigger:
       1. Reversal of direction (0 -> 1)
       2. Formation descent by INVADER_DROP_PX (8px)
       3. Edge hit flag reset (0)
       4. Ripple drop requested for upcoming pass
       5. Animation frame toggled once */
    TEST_ASSERT_EQ(invader_dir, 1);
    TEST_ASSERT_EQ(invader_origin_y, orig_y + INVADER_DROP_PX);
    TEST_ASSERT_EQ(invader_edge_hit, 0);
    TEST_ASSERT_EQ(invader_drop_request, 1);
    TEST_ASSERT_EQ(invader_anim_frame, 1);
    TEST_ASSERT_EQ(invader_cursor, 54);
}

static void test_invaders_rippling_drop_pass(void) {
    int i;
    unsigned int orig_y54, orig_y53;
    PRINT_TEST_NAME();

    setup_test_formation();
    for (i = 0; i < 55; ++i) {
        invader_pos_x[i] = 48 + (i % 11) * 16;
        invader_pos_y[i] = 40 + (i / 11) * 16;
    }

    orig_y54 = invader_pos_y[54];
    orig_y53 = invader_pos_y[53];

    /* Trigger edge reversal and drop request by stepping final invader 0 */
    invader_edge_hit = 1;
    invader_dir = 0;
    invader_cursor = 0;
    invaders_step_one();

    TEST_ASSERT_EQ(invader_drop_request, 1);
    TEST_ASSERT_EQ(invader_cursor, 54);

    /* Step Invader 54 (Row 4 bottom): must drop by 8px, while Invader 53 must NOT drop yet */
    invaders_step_one();
    TEST_ASSERT_EQ(invader_pos_y[54], orig_y54 + INVADER_DROP_PX);
    TEST_ASSERT_EQ(invader_pos_y[53], orig_y53);
    TEST_ASSERT_EQ(invader_cursor, 53);

    /* Step Invader 53: now Invader 53 drops by 8px */
    invaders_step_one();
    TEST_ASSERT_EQ(invader_pos_y[53], orig_y53 + INVADER_DROP_PX);
    TEST_ASSERT_EQ(invader_cursor, 52);

    /* Step remaining invaders 52 down to 0 through the drop pass */
    for (i = 52; i >= 0; --i) {
        invaders_step_one();
    }

    /* Pass complete: cursor wrapped to 54, drop_request reset to 0 */
    TEST_ASSERT_EQ(invader_cursor, 54);
    TEST_ASSERT_EQ(invader_drop_request, 0);

    /* On subsequent pass, stepping invader 54 advances X but does NOT drop Y again */
    invaders_step_one();
    TEST_ASSERT_EQ(invader_pos_y[54], orig_y54 + INVADER_DROP_PX);
}

static void test_invaders_check_low(void) {
    int i;
    PRINT_TEST_NAME();

    setup_test_formation();

    /* Full formation (row 4 alive at origin + 64):
       Safe formation above shields: origin = 50 -> row 4 at 114 (< 144) */
    set_formation_origin_y(50);
    TEST_ASSERT_EQ(invaders_check_low(), 0);

    /* Row 4 reaching shield top: origin = 144 - 64 = 80 -> row 4 at 144 */
    set_formation_origin_y(SHIELD_TOP_Y - 64);
    TEST_ASSERT_EQ(invaders_check_low(), 1);

    /* Row 4 reaching player tank level: origin = 184 - 64 = 120 -> row 4 at 184 */
    set_formation_origin_y(TANK_LOGICAL_Y - 64);
    TEST_ASSERT_EQ(invaders_check_low(), 2);

    /* Test with only row 0 alive (rows 1..4 killed): row 0 at origin + 0 */
    setup_test_formation();
    for (i = 11; i < 55; ++i) {
        invaders_kill(i);
    }
    set_formation_origin_y(50);
    TEST_ASSERT_EQ(invaders_check_low(), 0);

    set_formation_origin_y(SHIELD_TOP_Y);
    TEST_ASSERT_EQ(invaders_check_low(), 1);

    set_formation_origin_y(TANK_LOGICAL_Y);
    TEST_ASSERT_EQ(invaders_check_low(), 2);

    /* Test with actual invader_pos_y coordinate on lowest living invader (54) */
    setup_test_formation();
    invader_pos_y[54] = 100;
    TEST_ASSERT_EQ(invaders_check_low(), 0);

    invader_pos_y[54] = SHIELD_TOP_Y;
    TEST_ASSERT_EQ(invaders_check_low(), 1);

    invader_pos_y[54] = TANK_LOGICAL_Y;
    TEST_ASSERT_EQ(invaders_check_low(), 2);
}

int main(void) {
    fprintf(stderr, "=== Running Subsystem 1: Invaders Engine Tests ===\n");

    test_invaders_init();
    test_invaders_kill();
    test_invaders_step_one_cursor_advance();
    test_invaders_skip_dead();
    test_invaders_edge_hit_and_reversal();
    test_invaders_rippling_drop_pass();
    test_invaders_check_low();

    fprintf(stderr, "=== Subsystem 1: Invaders Engine Tests Complete ===\n");
    return 0;
}
