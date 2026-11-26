/*
 * tests/m7_adversarial_test.c - Milestone 7 Tier 5 Adversarial Coverage Hardening
 * Empirical stress harness testing corner cases and potential failure modes in:
 * 1. src/invaders_engine.s (1-invader speedup, boundary bounces, cursor wrap)
 * 2. src/collisions.s (bunker bitmap edge erosions, mid-air laser vs bomb)
 * 3. src/sound.s (register bounds, tempo underflow, SFX voice conflict & priority)
 * 4. src/game.s (wave wrap progression, 10-wave stress cycle, state recovery)
 */

#include "test.h"

/* Pointer to simulated VCSS registers at $C000 */
#define VCSS_REG ((volatile unsigned char *)0xC000)

/* Guard bytes around Window A ($A000-$AFFF) to detect shield buffer over/underflows */
#define GUARD_PRE  ((volatile unsigned char *)0x9FF0)
#define GUARD_POST ((volatile unsigned char *)0xAA00)

/* ==============================================================================
 * 1. Invaders Engine Adversarial Stress Tests
 * ============================================================================== */

/* Test 1.1: 1-Invader Speedup & 100% Duty Cycle */
static void test_one_invader_speedup_duty_cycle(void) {
    int test_indices[5];
    int sole_idx;
    int step;
    int t;
    PRINT_TEST_NAME();

    /* Test multiple distinct invaders across different rows and columns:
     * 0 (top-left squid), 10 (top-right squid), 27 (center crab),
     * 44 (bottom-left octo), 54 (bottom-right octo) */
    test_indices[0] = 0;
    test_indices[1] = 10;
    test_indices[2] = 27;
    test_indices[3] = 44;
    test_indices[4] = 54;

    for (t = 0; t < 5; ++t) {
        sole_idx = test_indices[t];
        reset_mock_environment();
        invaders_init();

        /* Kill all invaders except sole_idx */
        for (step = 0; step < 55; ++step) {
            if (step != sole_idx) {
                invaders_kill(step);
            }
        }
        TEST_ASSERT_EQ(invaders_alive_cnt, 1);
        TEST_ASSERT_EQ(invader_alive_grid[sole_idx], 1);

        invader_pos_x[sole_idx] = 100;
        invader_pos_y[sole_idx] = 60;
        invader_dir = 0; /* Moving right */
        invader_edge_hit = 0;

        /* Step for 10 frames: the single invader MUST step on EVERY single frame! */
        for (step = 0; step < 10; ++step) {
            unsigned char prev_x = invader_pos_x[sole_idx];
            invaders_step_one();
            /* Every single frame must advance position by INVADER_STEP_PX (3px) */
            TEST_ASSERT_EQ(invader_pos_x[sole_idx], prev_x + INVADER_STEP_PX);
        }
    }
}

/* Test 1.2: 1-Invader Edge Bounces at Screen Boundaries (X >= 292 and X < 17) */
static void test_one_invader_edge_bounces(void) {
    int step;
    PRINT_TEST_NAME();
    reset_mock_environment();
    invaders_init();

    /* Leave only invader 0 alive */
    for (step = 1; step < 55; ++step) {
        invaders_kill(step);
    }
    TEST_ASSERT_EQ(invaders_alive_cnt, 1);

    /* --- Right Edge Bounce (X >= 292) --- */
    invader_pos_x[0] = (289 & 0xFF);
    invader_pos_x_hi[0] = (289 >> 8);
    invader_pos_y[0] = 50;
    invader_dir = 0; /* Moving right */
    invader_edge_hit = 0;
    invader_drop_request = 0;

    /* Step 1: 289 + 3 = 292 -> edge hit latched */
    invaders_step_one();
    TEST_ASSERT_EQ(invader_pos_x[0] | (invader_pos_x_hi[0] << 8), 292);
    /* For invader 0, wrapping happens immediately at end of pass */
    TEST_ASSERT_EQ(invader_dir, 1); /* Reversed to left! */
    TEST_ASSERT_EQ(invader_drop_request, 1);

    /* Step 2: Next frame executes drop pass -> drops by 8px and steps left to 289 */
    invaders_step_one();
    TEST_ASSERT_EQ(invader_pos_y[0], 58);
    TEST_ASSERT_EQ(invader_pos_x[0] | (invader_pos_x_hi[0] << 8), 289);
    TEST_ASSERT_EQ(invader_dir, 1);
    TEST_ASSERT_EQ(invader_drop_request, 0); /* Cleared after pass */

    /* --- Left Edge Bounce (X < 17) --- */
    invader_pos_x[0] = 19;
    invader_pos_x_hi[0] = 0;
    invader_edge_hit = 0;
    invader_drop_request = 0;

    /* Step 1: 19 - 3 = 16 (< 17) -> edge hit latched */
    invaders_step_one();
    TEST_ASSERT_EQ(invader_pos_x[0], 16);
    TEST_ASSERT_EQ(invader_dir, 0); /* Reversed to right! */
    TEST_ASSERT_EQ(invader_drop_request, 1);

    /* Step 2: Drops by 8px and steps right to 19 */
    invaders_step_one();
    TEST_ASSERT_EQ(invader_pos_y[0], 66);
    TEST_ASSERT_EQ(invader_pos_x[0], 19);
    TEST_ASSERT_EQ(invader_dir, 0);
    TEST_ASSERT_EQ(invader_drop_request, 0);
}

/* Test 1.3: Cursor Out-of-Bounds Recovery */
static void test_invader_cursor_bounds_recovery(void) {
    PRINT_TEST_NAME();
    reset_mock_environment();
    invaders_init();

    /* Corrupt cursor to out-of-bounds value (e.g. 100, 200, 255) */
    invader_cursor = 100;
    invaders_step_one();

    /* Cursor should automatically recover and step highest alive invader (54 -> 53) */
    TEST_ASSERT_EQ(invader_cursor, 53);

    invader_cursor = 255;
    invaders_step_one();
    TEST_ASSERT_EQ(invader_cursor, 53);
}

/* ==============================================================================
 * 2. Collisions Subsystem Adversarial Stress Tests
 * ============================================================================== */

/* Test 2.1: Pixel-Perfect Bunker Bitmap Edge Erosion (Bunkers 0..3) */
static void test_bunker_bitmap_edge_erosion(void) {
    volatile unsigned char *shield_vram = (volatile unsigned char *)0xA000;
    int b;
    /* Bunker X boundaries: 24 pixels each
     * Bunker 0: 40..63
     * Bunker 1: 112..135
     * Bunker 2: 184..207
     * Bunker 3: 256..279 */
    unsigned int bunker_starts[4] = {40, 112, 184, 256};

    PRINT_TEST_NAME();

    for (b = 0; b < 4; ++b) {
        unsigned int left_x = bunker_starts[b];
        unsigned int right_x = left_x + 23;

        reset_mock_environment();
        shields_init();

        /* Verify solid pixel at left boundary */
        TEST_ASSERT_EQ(shield_check_collision(left_x, 155), 1);
        /* Verify empty pixel 1px outside left boundary */
        TEST_ASSERT_EQ(shield_check_collision(left_x - 1, 155), 1); /* 2px missile touches left_x! */
        TEST_ASSERT_EQ(shield_check_collision(left_x - 2, 155), 0); /* 2px missile misses completely */

        /* Verify solid pixel at right boundary */
        TEST_ASSERT_EQ(shield_check_collision(right_x, 155), 1);
        /* 1px outside right boundary: missile at right_x + 1 has shaft at right_x+1..right_x+2 (misses) */
        TEST_ASSERT_EQ(shield_check_collision(right_x + 1, 155), 0);

        /* Player missile hitting exactly at left edge (left_x) */
        p_missile_active = 1;
        p_missile_x = left_x;
        p_missile_y = 155;
        collision_player_missile_vs_shields();
        TEST_ASSERT_EQ(p_missile_active, 0);

        /* Verify crater eroded at left edge */
        TEST_ASSERT_EQ(shield_check_collision(left_x, 155), 0);
    }
}

/* Test 2.2: Extreme Shield Coordinates Buffer Over/Underflow Immunity */
static void test_shield_erosion_guard_bands(void) {
    int i;
    PRINT_TEST_NAME();
    reset_mock_environment();
    shields_init();

    /* Fill guard memory around Window A ($A000-$AFFF) with canary values ($5A) */
    for (i = 0; i < 16; ++i) {
        GUARD_PRE[i] = 0x5A;
        GUARD_POST[i] = 0x5A;
    }

    /* 1. Player missile upward crater at extreme top row: Y = 144 (SHIELD_TOP_Y) */
    p_missile_active = 1;
    p_missile_x = 48;
    p_missile_y = SHIELD_TOP_Y;
    collision_player_missile_vs_shields();

    /* 2. Invader missile downward crater at extreme bottom row: Y = 175 (SHIELD_BOTTOM_Y) */
    im_active[0] = 1;
    im_x[0] = 48;
    im_y[0] = SHIELD_BOTTOM_Y;
    collision_invader_missiles_vs_shields();

    /* 3. Extreme left and right coordinates: X = 0 and X = 319 */
    shield_erode_crater(0, 150, 0);   /* Upward at X=0 */
    shield_erode_crater(0, 150, 1);   /* Downward at X=0 */
    shield_erode_crater(319, 150, 0); /* Upward at X=319 */
    shield_erode_crater(319, 150, 1); /* Downward at X=319 */

    /* Verify all canary bytes before $A000 and after $A9FF are completely intact! */
    for (i = 0; i < 16; ++i) {
        TEST_ASSERT_EQ(GUARD_PRE[i], 0x5A);
        TEST_ASSERT_EQ(GUARD_POST[i], 0x5A);
    }
}

/* Test 2.3: Mid-Air Laser vs Bomb Collision Vertical & Horizontal Tolerance Exhaustion */
static void test_midair_missile_collision_tolerances(void) {
    int dy;
    PRINT_TEST_NAME();

    /* Vertical Tolerance Test: |Y_P - Y_I| <= 4 */
    for (dy = -6; dy <= 6; ++dy) {
        reset_mock_environment();
        p_missile_active = 1;
        p_missile_x = 100;
        p_missile_y = 100;

        im_active[0] = 1;
        im_x[0] = 100;
        im_y[0] = 100 + dy;

        collision_missile_vs_missile();

        if (dy >= -4 && dy <= 4) {
            /* Delta in [-4, +4] MUST collide */
            TEST_ASSERT_EQ(p_missile_active, 0);
            TEST_ASSERT_EQ(im_active[0], 0);
        } else {
            /* Delta outside [-4, +4] MUST miss */
            TEST_ASSERT_EQ(p_missile_active, 1);
            TEST_ASSERT_EQ(im_active[0], 1);
        }
    }

    /* Horizontal Tolerance Test: 2px wide missiles */
    /* P = 100 (shaft at 100..101) */
    /* I = 99  (shaft at 99..100) -> touches at 100 -> HIT */
    reset_mock_environment();
    p_missile_active = 1; p_missile_x = 100; p_missile_y = 100;
    im_active[0] = 1; im_x[0] = 99; im_y[0] = 100;
    collision_missile_vs_missile();
    TEST_ASSERT_EQ(p_missile_active, 0);
    TEST_ASSERT_EQ(im_active[0], 0);

    /* I = 101 (shaft at 101..102) -> touches at 101 -> HIT */
    reset_mock_environment();
    p_missile_active = 1; p_missile_x = 100; p_missile_y = 100;
    im_active[0] = 1; im_x[0] = 101; im_y[0] = 100;
    collision_missile_vs_missile();
    TEST_ASSERT_EQ(p_missile_active, 0);
    TEST_ASSERT_EQ(im_active[0], 0);

    /* I = 98 (shaft at 98..99) -> gap at 99 -> MISS */
    reset_mock_environment();
    p_missile_active = 1; p_missile_x = 100; p_missile_y = 100;
    im_active[0] = 1; im_x[0] = 98; im_y[0] = 100;
    collision_missile_vs_missile();
    TEST_ASSERT_EQ(p_missile_active, 1);
    TEST_ASSERT_EQ(im_active[0], 1);

    /* I = 102 (shaft at 102..103) -> gap at 101 -> MISS */
    reset_mock_environment();
    p_missile_active = 1; p_missile_x = 100; p_missile_y = 100;
    im_active[0] = 1; im_x[0] = 102; im_y[0] = 100;
    collision_missile_vs_missile();
    TEST_ASSERT_EQ(p_missile_active, 1);
    TEST_ASSERT_EQ(im_active[0], 1);

    /* Multiple bombs: bomb 0 misses, bomb 1 hits, bomb 2 misses */
    reset_mock_environment();
    p_missile_active = 1; p_missile_x = 100; p_missile_y = 100;
    im_active[0] = 1; im_x[0] = 50;  im_y[0] = 100; /* Miss */
    im_active[1] = 1; im_x[1] = 100; im_y[1] = 100; /* Hit! */
    im_active[2] = 1; im_x[2] = 200; im_y[2] = 100; /* Miss */
    collision_missile_vs_missile();
    TEST_ASSERT_EQ(p_missile_active, 0);
    TEST_ASSERT_EQ(im_active[0], 1); /* Still active */
    TEST_ASSERT_EQ(im_active[1], 0); /* Destroyed */
    TEST_ASSERT_EQ(im_active[2], 1); /* Still active */
}

/* ==============================================================================
 * 3. Sound Subsystem Adversarial Stress Tests
 * ============================================================================== */

/* Helper: assert 6-bit UF4.2 rates, 6-bit DUF4.3+8 (+1) levels/sustains, and 7-bit drive */
static void assert_timbre_bitfield_bounds(volatile unsigned char *t) {
    TEST_ASSERT((t[1] | t[2] | t[4] | t[9] | t[10] | t[12]) <= 63);
    TEST_ASSERT(((t[3] | t[5] | t[11] | t[13]) & 0x40) == 0);
    TEST_ASSERT((t[16] | t[17]) <= 63);
    TEST_ASSERT(t[20] <= 237 && t[22] <= 95);
}

/* Test 3.1: VCSS Hardware Voice & Timbre Register Bounds */
static void test_vcss_register_bounds(void) {
    int v;
    int t;
    PRINT_TEST_NAME();
    reset_mock_environment();
    sound_init();

    /* Master volume check: 63 = 1.0X unity in DUF4.3+8 (+1) (<= 71 mixer ceiling) */
    TEST_ASSERT_EQ(VCSS_REG[0x00], 63); /* Left */
    TEST_ASSERT_EQ(VCSS_REG[0x01], 63); /* Right */

    /* Check all 8 voices are configured within 0..71 mixer bounds (Title music 53..56, SFX 52..71) */
    for (v = 0; v < 8; ++v) {
        int base = 0x40 + v * 8;
        unsigned char style = VCSS_REG[base + 2];
        unsigned char left_lvl = VCSS_REG[base + 4];
        unsigned char right_lvl = VCSS_REG[base + 5];

        TEST_ASSERT_LE(style & 0x03, 3);
        TEST_ASSERT(v < 4 ? (left_lvl >= 53 && left_lvl <= 56 && right_lvl >= 53 && right_lvl <= 56)
                          : (left_lvl >= 52 && left_lvl <= 71 && right_lvl >= 52 && right_lvl <= 71));
    }

    /* During gameplay, music ducks below foreground march and SFX */
    game_state = 1;
    sound_tick();
    for (v = 0; v < 4; ++v) {
        int base = 0x40 + v * 8;
        TEST_ASSERT(VCSS_REG[base + 4] <= 45 && VCSS_REG[base + 5] <= 45);
    }
    TEST_ASSERT_EQ(VCSS_REG[0x40 + (4 * 8) + 4], 65);
    TEST_ASSERT_EQ(VCSS_REG[0x40 + (4 * 8) + 5], 65);

    /* Check all 4 resident timbres ($C080..$C0FF) */
    for (t = 0; t < 4; ++t) {
        assert_timbre_bitfield_bounds(VCSS_REG + 0x80 + (t * 32));
    }

    /* Swap in UFO warble timbre on Timbre 1 ($C0A0), verify bounds, and restore march */
    sfx_start_ufo();
    assert_timbre_bitfield_bounds(VCSS_REG + 0x80 + (1 * 32));
    sfx_stop_ufo();
    assert_timbre_bitfield_bounds(VCSS_REG + 0x80 + (1 * 32));
}

/* Test 3.2: Tempo Protection Under Extreme Alive Counts (55, 1, 0, Overflows) */
static void test_sound_tempo_overflow_protection(void) {
    int f;
    PRINT_TEST_NAME();
    reset_mock_environment();
    sound_init();
    game_state = 1;

    /* 55 alive */
    invaders_alive_cnt = 55;
    sound_march_timer = 0;
    sound_tick();
    TEST_ASSERT_EQ(sound_march_tempo, 55);

    /* 1 alive -> clamped to 4 */
    invaders_alive_cnt = 1;
    sound_march_timer = 0;
    sound_tick();
    TEST_ASSERT_EQ(sound_march_tempo, 4);

    /* 500-tick sustained stress run with 1 alive: timer must NEVER underflow or exceed 4 */
    for (f = 0; f < 500; ++f) {
        sound_tick();
        TEST_ASSERT_LE(sound_march_timer, 4);
        TEST_ASSERT_NE(sound_march_timer, 255);
    }

    /* 0 alive: march countdown must halt completely */
    invaders_alive_cnt = 0;
    sound_march_timer = 3;
    sound_tick();
    /* Timer must NOT decrement when no invaders alive */
    TEST_ASSERT_EQ(sound_march_timer, 3);
}

/* Test 3.3: SFX Priority and Channel Conflict Safety */
static void test_sfx_priority_and_channel_safety(void) {
    PRINT_TEST_NAME();
    reset_mock_environment();
    sound_init();

    /* 1. Trigger Tank Explosion (high priority, duration 70 frames) */
    sfx_play_tank_explosion();
    TEST_ASSERT_EQ(sfx_explosion_timer, 70);

    /* 2. Attempt to interrupt with Invader Explosion while timer is 70:
     * MUST BE BLOCKED! Tank explosion has priority! */
    sfx_play_invader_explosion();
    TEST_ASSERT_EQ(sfx_explosion_timer, 70);

    /* 3. Count down until timer is 8 */
    sfx_explosion_timer = 8;
    /* Now invader explosion CAN play */
    sfx_play_invader_explosion();
    TEST_ASSERT_EQ(sfx_explosion_timer, 8);

    /* 4. Tank explosion preempts invader explosion */
    sfx_play_tank_explosion();
    TEST_ASSERT_EQ(sfx_explosion_timer, 70);

    /* 5. Channel independence: Laser on Voice 5, UFO on Voice 6, March on Voice 4 */
    sfx_play_laser();
    TEST_ASSERT_GT(sfx_laser_timer, 0);
    TEST_ASSERT_EQ(VCSS_REG[0x40 + 5 * 8 + 3], 120); /* Voice 5 velocity */

    sfx_start_ufo();
    TEST_ASSERT_EQ(sfx_ufo_state, 1);
    TEST_ASSERT_EQ(VCSS_REG[0x40 + 6 * 8 + 3], 110); /* Voice 6 velocity */

    sfx_stop_ufo();
    sfx_play_march();
    TEST_ASSERT_EQ(VCSS_REG[0x40 + 4 * 8 + 3], 115); /* Voice 4 velocity */

    /* Verify Tank Explosion on Voice 7 still has full velocity */
    TEST_ASSERT_EQ(VCSS_REG[0x40 + 7 * 8 + 3], 127); /* Voice 7 velocity */
}

/* ==============================================================================
 * 4. Game Loop & Wave Wrap Progression Adversarial Tests
 * ============================================================================== */

/* Test 4.1: 10-Wave Consecutive Progression & Shield-Top Clamping */
static void test_wave_wrap_progression_cycles(void) {
    int w;
    PRINT_TEST_NAME();
    reset_mock_environment();
    game_start_new();

    TEST_ASSERT_EQ(current_level, 1);
    TEST_ASSERT_EQ(current_wave, 0);
    TEST_ASSERT_EQ(invader_origin_y, 36);
    TEST_ASSERT_EQ(invaders_check_low(), 0);

    /* Waves 1..5 (Levels 2..6): descend by 8px down to Y = 76 */
    for (w = 1; w <= 5; ++w) {
        game_next_wave();
        TEST_ASSERT_EQ(current_level, (unsigned int)(w + 1));
        TEST_ASSERT_EQ(current_wave, (unsigned char)w);
        TEST_ASSERT_EQ(invader_origin_y, (unsigned int)(36 + w * 8));
        TEST_ASSERT_EQ(invader_pos_y[54], (unsigned char)(invader_origin_y + 64));
        TEST_ASSERT_EQ(invaders_check_low(), 0);
    }
    TEST_ASSERT_EQ(invader_origin_y, 76);

    /* Waves 6..10 (Levels 7..11): remain clamped at Y = 76 without wrapping */
    for (w = 6; w <= 10; ++w) {
        game_next_wave();
        TEST_ASSERT_EQ(current_level, (unsigned int)(w + 1));
        TEST_ASSERT_EQ(current_wave, (unsigned char)w);
        TEST_ASSERT_EQ(invader_origin_y, 76);
        TEST_ASSERT_EQ(invader_pos_y[54], 140);
        TEST_ASSERT_EQ(invaders_check_low(), 0);
    }
}

/* Test 4.2: High Wave & Saturation Clamping */
static void test_wave_corruption_recovery(void) {
    PRINT_TEST_NAME();
    reset_mock_environment();
    game_start_new();

    /* Force high wave counter: must clamp altitude at 76 without overflowing */
    current_wave = 99;
    current_level = 100;
    game_next_wave();

    TEST_ASSERT_EQ(current_level, 101);
    TEST_ASSERT_EQ(current_wave, 100);
    TEST_ASSERT_EQ(invader_origin_y, 76);
    TEST_ASSERT_EQ(invader_pos_y[54], 140);
    TEST_ASSERT_EQ(invaders_check_low(), 0);
    TEST_ASSERT_EQ(invaders_alive_cnt, 55);

    /* Verify 8-bit wave and 16-bit level saturate instead of wrapping to 0 */
    current_wave = 255;
    current_level = 65535U;
    game_next_wave();
    TEST_ASSERT_EQ(current_level, 65535U);
    TEST_ASSERT_EQ(current_wave, 255);
    TEST_ASSERT_EQ(invader_origin_y, 76);
}

/* ==============================================================================
 * Main Test Runner
 * ============================================================================== */
int main(void) {
    fprintf(stderr, "=== Running M7 Tier 5 Adversarial Coverage Hardening Tests ===\n");

    /* Subsystem 1: Invaders Engine */
    test_one_invader_speedup_duty_cycle();
    test_one_invader_edge_bounces();
    test_invader_cursor_bounds_recovery();

    /* Subsystem 2: Collisions */
    test_bunker_bitmap_edge_erosion();
    test_shield_erosion_guard_bands();
    test_midair_missile_collision_tolerances();

    /* Subsystem 3: Sound */
    test_vcss_register_bounds();
    test_sound_tempo_overflow_protection();
    test_sfx_priority_and_channel_safety();

    /* Subsystem 4: Game & Wave Progression */
    test_wave_wrap_progression_cycles();
    test_wave_corruption_recovery();

    fprintf(stderr, "=== M7 Tier 5 Adversarial Coverage Hardening Tests Complete: ALL PASSED ===\n");
    return 0;
}
