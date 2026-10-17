/*
 * SPDX-License-Identifier: MIT
 * M4 Iteration 3 Remediation - Adversarial Stress & Exhaustive Oracles Harness
 */

#include "test.h"

static void setup_test_formation(void) {
    int i;
    reset_mock_environment();
    invaders_init();
    for (i = 0; i < 55; ++i) {
        invader_pos_x[i] = 48 + (i % 11) * 16;
        invader_pos_y[i] = 40 + (i / 11) * 16;
        invader_alive_grid[i] = 1;
    }
    invaders_alive_cnt = 55;
    invader_cursor = 0;
    invader_dir = 0;
    invader_edge_hit = 0;
    invader_drop_request = 0;
    invader_anim_frame = 0;
}

/* ==============================================================================
 * Test 1: Adversarial Sparse Formations & Multi-Pass Rippling Drop
 * ============================================================================== */
static void test_sparse_checkerboard_rippling_drop(void) {
    int i;
    unsigned char expected_y[55];
    PRINT_TEST_NAME();

    setup_test_formation();

    /* Kill every other invader to create a checkerboard */
    invaders_alive_cnt = 0;
    for (i = 0; i < 55; ++i) {
        if (i % 2 == 1) {
            invader_alive_grid[i] = 0;
        } else {
            invader_alive_grid[i] = 1;
            invaders_alive_cnt++;
        }
        expected_y[i] = invader_pos_y[i];
    }
    TEST_ASSERT_EQ(invaders_alive_cnt, 28);

    /* Move formation to right edge and arm edge hit */
    invader_edge_hit = 1;
    invader_dir = 0;
    invader_cursor = 54; /* index 54 is alive (54%2 == 0) */
    invaders_step_one();  /* steps 54, cursor wraps to 0, handle_wrap flips dir and sets drop_request */

    TEST_ASSERT_EQ(invader_cursor, 0);
    TEST_ASSERT_EQ(invader_drop_request, 1);
    TEST_ASSERT_EQ(invader_dir, 1); /* Now moving left */
    TEST_ASSERT_EQ(invader_anim_frame, 1);

    /* Step through the drop pass one alive invader at a time */
    for (i = 0; i < 55; ++i) {
        if (invader_alive_grid[i]) {
            /* Before stepping invader i, its Y must still be old Y */
            TEST_ASSERT_EQ(invader_pos_y[i], expected_y[i]);

            /* Step it */
            invaders_step_one();

            /* Now its Y must have dropped by 8 */
            expected_y[i] += 8;
            TEST_ASSERT_EQ(invader_pos_y[i], expected_y[i]);
        }
    }

    /* Pass complete: cursor wrapped to 0, drop_request cleared */
    TEST_ASSERT_EQ(invader_cursor, 0);
    TEST_ASSERT_EQ(invader_drop_request, 0);
    TEST_ASSERT_EQ(invader_anim_frame, 0);

    /* Verify subsequent step advances X by -2, but Y does NOT drop */
    {
        unsigned char y_before = invader_pos_y[0];
        unsigned char x_before = invader_pos_x[0];
        invaders_step_one();
        TEST_ASSERT_EQ(invader_pos_y[0], y_before);
        TEST_ASSERT_EQ(invader_pos_x[0], x_before - 2);
    }
}

static void test_single_invader_rippling_drop(void) {
    int i;
    PRINT_TEST_NAME();

    /* Test single alien at index 54 (bottom right) */
    setup_test_formation();
    for (i = 0; i < 54; ++i) {
        invader_alive_grid[i] = 0;
    }
    invaders_alive_cnt = 1;
    invader_cursor = 0;
    invader_pos_x[54] = 239; /* 1 step away from edge >= 240 */
    invader_pos_y[54] = 100;

    /* Step 1: should find 54, step X to 241 (hit right edge), wrap cursor to 0 */
    invaders_step_one();
    TEST_ASSERT_EQ(invader_pos_x[54], 241);
    TEST_ASSERT_EQ(invader_pos_y[54], 100);
    TEST_ASSERT_EQ(invader_cursor, 0);
    TEST_ASSERT_EQ(invader_drop_request, 1);
    TEST_ASSERT_EQ(invader_dir, 1); /* Flipped to left */

    /* Step 2: should find 54, drop Y by 8 to 108, step X to 239 (left), wrap cursor to 0 */
    invaders_step_one();
    TEST_ASSERT_EQ(invader_pos_x[54], 239);
    TEST_ASSERT_EQ(invader_pos_y[54], 108);
    TEST_ASSERT_EQ(invader_cursor, 0);
    TEST_ASSERT_EQ(invader_drop_request, 0); /* Cleared for next pass */

    /* Step 3: next pass, should step X to 237, Y stays 108 */
    invaders_step_one();
    TEST_ASSERT_EQ(invader_pos_x[54], 237);
    TEST_ASSERT_EQ(invader_pos_y[54], 108);
}

static void test_multi_pass_formation_geometry_invariance(void) {
    int pass, step;
    PRINT_TEST_NAME();

    setup_test_formation();

    /* Run 3 full formation passes (3 * 55 = 165 steps) */
    for (pass = 0; pass < 3; ++pass) {
        for (step = 0; step < 55; ++step) {
            invaders_step_one();
        }
        /* After every full pass, verify that horizontal distance between adjacent columns is 16px */
        {
            int col, row;
            for (row = 0; row < 5; ++row) {
                for (col = 0; col < 10; ++col) {
                    int idx1 = row * 11 + col;
                    int idx2 = row * 11 + col + 1;
                    int dx = invader_pos_x[idx2] - invader_pos_x[idx1];
                    TEST_ASSERT_EQ(dx, 16);
                }
            }
            /* And vertical distance between rows is 16px */
            for (col = 0; col < 11; ++col) {
                for (row = 0; row < 4; ++row) {
                    int idx1 = row * 11 + col;
                    int idx2 = (row + 1) * 11 + col;
                    int dy = invader_pos_y[idx2] - invader_pos_y[idx1];
                    TEST_ASSERT_EQ(dy, 16);
                }
            }
        }
    }
}

/* ==============================================================================
 * Test 2: Alien Bomb Drop Bottom-Up Scanning Oracle Across All Rows & Cols
 * ============================================================================== */
static void test_alien_bomb_exhaustive_column_scan(void) {
    int col, target_row, r;
    PRINT_TEST_NAME();

    reset_mock_environment();
    missiles_init();
    invaders_init();

    /* Position invaders in fixed grid */
    for (r = 0; r < 55; ++r) {
        invader_pos_x[r] = 40 + (r % 11) * 18;
        invader_pos_y[r] = 30 + (r / 11) * 14;
    }

    /* Test all 11 columns */
    for (col = 0; col < 11; ++col) {
        /* Test each row 4..0 being the lowest alive row */
        for (target_row = 4; target_row >= 0; --target_row) {
            int target_idx = target_row * 11 + col;

            /* Set alive grid for this column */
            for (r = 0; r < 5; ++r) {
                int idx = r * 11 + col;
                invader_alive_grid[idx] = (r <= target_row) ? 1 : 0;
            }

            /* Trigger missile drop from column 'col' */
            im_active[0] = 0;
            im_reload_timer = 0;
            game_frame_cnt = col; /* col % 11 == col */

            missiles_update();

            /* Bomb should have spawned at target_idx */
            TEST_ASSERT_EQ(im_active[0], 1);
            TEST_ASSERT_EQ(im_x[0], invader_pos_x[target_idx] + 5);
            TEST_ASSERT_EQ(im_y[0], invader_pos_y[target_idx] + 8);
        }

        /* Test when all 5 rows in this column are dead */
        for (r = 0; r < 5; ++r) {
            invader_alive_grid[r * 11 + col] = 0;
        }
        im_active[0] = 0;
        im_reload_timer = 0;
        game_frame_cnt = col;

        missiles_update();

        /* No bomb should have spawned, reload timer reset to 15 */
        TEST_ASSERT_EQ(im_active[0], 0);
        TEST_ASSERT_EQ(im_reload_timer, 15);
    }
}

/* ==============================================================================
 * Test 3: Exhaustive 2D Hitbox Sweeps vs Theoretical Mathematical Oracles
 * ============================================================================== */
static void test_exhaustive_player_missile_vs_invader(void) {
    int test_x;
    PRINT_TEST_NAME();

    reset_mock_environment();

    /* Invader 0 placed at X=100, Y=50 (width 12 -> 100..111) */
    invader_pos_x[0] = 100;
    invader_pos_y[0] = 50;
    invader_alive_grid[0] = 1;
    invaders_alive_cnt = 1;

    /* Sweep missile X from 80 to 130 at hit Y=52 */
    for (test_x = 80; test_x <= 130; ++test_x) {
        int expected_hit;

        /* Target is 100..111 (width 12). Missile is test_x..test_x+1 (width 2).
         * Overlap occurs iff (test_x + 1 >= 100) && (test_x <= 111)
         * i.e., test_x in [99, 111]
         */
        expected_hit = (test_x >= 99 && test_x <= 111) ? 1 : 0;

        invader_alive_grid[0] = 1;
        p_missile_active = 1;
        p_missile_x = test_x;
        p_missile_y = 52;

        collision_player_missile_vs_invaders();

        if (expected_hit) {
            if (p_missile_active != 0 || invader_alive_grid[0] != 0) {
                fprintf(stderr, "FAIL: Expected hit at test_x=%d, but got miss!\n", test_x);
                assert(0);
            }
        } else {
            if (p_missile_active != 1 || invader_alive_grid[0] != 1) {
                fprintf(stderr, "FAIL: Expected miss at test_x=%d, but got hit!\n", test_x);
                assert(0);
            }
        }
    }
    fprintf(stderr, "  Exhaustive X sweep [80..130] vs Invader at X=100: 13 hits [99..111], 38 misses verified: OK\n");
}

static void test_exhaustive_player_missile_vs_ufo(void) {
    int test_x;
    PRINT_TEST_NAME();

    reset_mock_environment();

    /* UFO at X=100, Y=UFO_LOGICAL_Y (width 16 -> 100..115) */
    ufo_x = 100;
    ufo_y = UFO_LOGICAL_Y;

    /* Sweep missile X from 80 to 130 */
    for (test_x = 80; test_x <= 130; ++test_x) {
        /* Overlap iff test_x in [99, 115] (17 positions) */
        int expected_hit = (test_x >= 99 && test_x <= 115) ? 1 : 0;

        ufo_active = 1;
        p_missile_active = 1;
        p_missile_x = test_x;
        p_missile_y = UFO_LOGICAL_Y + 4;

        collision_player_missile_vs_ufo();

        if (expected_hit) {
            if (ufo_active != 0 || p_missile_active != 0) {
                fprintf(stderr, "FAIL: Expected UFO hit at test_x=%d\n", test_x);
                assert(0);
            }
        } else {
            if (ufo_active != 1 || p_missile_active != 1) {
                fprintf(stderr, "FAIL: Expected UFO miss at test_x=%d\n", test_x);
                assert(0);
            }
        }
    }
    fprintf(stderr, "  Exhaustive X sweep [80..130] vs UFO at X=100: 17 hits [99..115], 34 misses verified: OK\n");
}

static void test_exhaustive_bomb_vs_player_tank(void) {
    int test_x;
    PRINT_TEST_NAME();

    reset_mock_environment();

    /* Tank at X=100, Y=TANK_LOGICAL_Y (width 16 -> 100..115) */
    player_x = 100;
    player_y = TANK_LOGICAL_Y;

    /* Sweep bomb X from 80 to 130 */
    for (test_x = 80; test_x <= 130; ++test_x) {
        /* Overlap iff test_x in [99, 115] (17 positions) */
        int expected_hit = (test_x >= 99 && test_x <= 115) ? 1 : 0;

        player_alive = 1;
        player_lives = 3;
        im_active[0] = 1;
        im_x[0] = test_x;
        im_y[0] = TANK_LOGICAL_Y + 4;

        collision_invader_missiles_vs_player();

        if (expected_hit) {
            if (player_alive != 0 || im_active[0] != 0) {
                fprintf(stderr, "FAIL: Expected tank hit at test_x=%d\n", test_x);
                assert(0);
            }
        } else {
            if (player_alive != 1 || im_active[0] != 1) {
                fprintf(stderr, "FAIL: Expected tank miss at test_x=%d\n", test_x);
                assert(0);
            }
        }
    }
    fprintf(stderr, "  Exhaustive X sweep [80..130] vs Tank at X=100: 17 hits [99..115], 34 misses verified: OK\n");
}

static void test_exhaustive_missile_vs_missile(void) {
    int test_x;
    PRINT_TEST_NAME();

    reset_mock_environment();

    /* Player missile at X=100, Y=100 (shaft at 100..101) */
    p_missile_x = 100;
    p_missile_y = 100;

    /* Sweep alien bomb X from 90 to 110 */
    for (test_x = 90; test_x <= 110; ++test_x) {
        /* Overlap iff test_x in [99, 101] (3 positions: 99..100 touches 100, 100..101 touches 100..101, 101..102 touches 101) */
        int expected_hit = (test_x >= 99 && test_x <= 101) ? 1 : 0;

        p_missile_active = 1;
        im_active[0] = 1;
        im_x[0] = test_x;
        im_y[0] = 100;

        collision_missile_vs_missile();

        if (expected_hit) {
            if (p_missile_active != 0 || im_active[0] != 0) {
                fprintf(stderr, "FAIL: Expected mid-air hit at test_x=%d\n", test_x);
                assert(0);
            }
        } else {
            if (p_missile_active != 1 || im_active[0] != 1) {
                fprintf(stderr, "FAIL: Expected mid-air miss at test_x=%d\n", test_x);
                assert(0);
            }
        }
    }
    fprintf(stderr, "  Exhaustive X sweep [90..110] vs Missile at X=100: 3 hits [99..101], 18 misses verified: OK\n");
}

/* ==============================================================================
 * Test 4: Hardware Sprite S_X Boundary Mapping Safety
 * ============================================================================== */
static void test_hardware_sprite_boundary_mapping(void) {
    unsigned int test_x_vals[] = { 0, 1, 16, 100, 240, 288, 319 };
    int i;
    PRINT_TEST_NAME();

    reset_mock_environment();

    for (i = 0; i < sizeof(test_x_vals)/sizeof(test_x_vals[0]); ++i) {
        unsigned int x = test_x_vals[i];
        unsigned int expected_sx = (40 - 6) + 2 * x;
        unsigned char *vcga_sprite_ptr;
        unsigned int actual_sx;

        p_missile_active = 1;
        p_missile_x = x;
        p_missile_y = 50;

        update_missile_sprites();

        /* Sprite 8 S_X register is at offset (8 * 8) + 0 in VCGA sprite memory ($D100) */
        vcga_sprite_ptr = (unsigned char *)(0xD100 + 8 * 8);
        actual_sx = vcga_sprite_ptr[0] | (vcga_sprite_ptr[1] << 8);

        TEST_ASSERT_EQ(actual_sx, expected_sx);
    }
    fprintf(stderr, "  Hardware sprite S_X mapping verified across boundary range [0..319]: OK\n");
}

/* ==============================================================================
 * Main Test Runner
 * ============================================================================== */
int main(void) {
    fprintf(stderr, "=== Running Empirical Challenger Stress Harness ===\n");

    test_sparse_checkerboard_rippling_drop();
    test_single_invader_rippling_drop();
    test_multi_pass_formation_geometry_invariance();
    test_alien_bomb_exhaustive_column_scan();
    test_exhaustive_player_missile_vs_invader();
    test_exhaustive_player_missile_vs_ufo();
    test_exhaustive_bomb_vs_player_tank();
    test_exhaustive_missile_vs_missile();
    test_hardware_sprite_boundary_mapping();

    fprintf(stderr, "=== Empirical Challenger Stress Harness PASSED (100%%) ===\n");
    return 0;
}
