/*
 * tests/m4_stress_test.c - Comprehensive Empirical Stress Harness for M4 Remediation
 * Written by m4_challenger_2 to stress test all 7 remediation items.
 */

#include "test.h"

/* Pointer to simulated VCGA Sprite Registers at $D100 */
#define VCGA_SPRITES ((volatile unsigned char *)0xD100)

static unsigned int get_sprite_x(int sprite_idx) {
    int base = sprite_idx * 8;
    return VCGA_SPRITES[base] | (VCGA_SPRITES[base + 1] << 8);
}

static unsigned int get_sprite_y(int sprite_idx) {
    int base = sprite_idx * 8;
    return VCGA_SPRITES[base + 2] | (VCGA_SPRITES[base + 3] << 8);
}

static unsigned char get_sprite_flags(int sprite_idx) {
    int base = sprite_idx * 8;
    return VCGA_SPRITES[base + 6];
}

#define SPRITE_ENABLE 0x80

/* ==============================================================================
 * Test 1: Hardware Sprite Coordinates & Register Mapping (104 + 2X, 40 + 2Y)
 * ============================================================================== */
static void test_sprite_coordinates_stress(void) {
    PRINT_TEST_NAME();
    reset_mock_environment();

    /* 1. Player Tank Sprite (Sprite 0 at $D100) */
    player_alive = 1;

    /* Center */
    player_x = 152;
    player_y = 184;
    update_player_sprite();
    TEST_ASSERT_EQ(get_sprite_x(0), 104 + (152 * 2)); /* 408 */
    TEST_ASSERT_EQ(get_sprite_y(0), 40 + (184 * 2));  /* 408 */
    TEST_ASSERT_TRUE(get_sprite_flags(0) & SPRITE_ENABLE);

    /* Min boundary */
    player_x = TANK_MIN_X; /* 16 */
    update_player_sprite();
    TEST_ASSERT_EQ(get_sprite_x(0), 104 + (16 * 2));  /* 136 */

    /* Max boundary */
    player_x = TANK_MAX_X; /* 288 */
    update_player_sprite();
    TEST_ASSERT_EQ(get_sprite_x(0), 104 + (288 * 2)); /* 680 */

    /* Tank Destroyed -> Sprite Disabled */
    player_alive = 0;
    update_player_sprite();
    TEST_ASSERT_FALSE(get_sprite_flags(0) & SPRITE_ENABLE);

    /* 2. Mystery UFO Sprite (Sprite 4 at $D120) */
    ufo_active = 1;
    ufo_y = UFO_LOGICAL_Y; /* 12 */

    /* Start edge left */
    ufo_x = 0;
    update_ufo_sprite();
    TEST_ASSERT_EQ(get_sprite_x(4), 104);             /* 104 */
    TEST_ASSERT_EQ(get_sprite_y(4), 40 + (12 * 2));   /* 64 */
    TEST_ASSERT_TRUE(get_sprite_flags(4) & SPRITE_ENABLE);

    /* End edge right */
    ufo_x = 320;
    update_ufo_sprite();
    TEST_ASSERT_EQ(get_sprite_x(4), 104 + 640);       /* 744 */
    TEST_ASSERT_EQ(get_sprite_y(4), 64);

    /* UFO Inactive */
    ufo_active = 0;
    update_ufo_sprite();
    TEST_ASSERT_FALSE(get_sprite_flags(4) & SPRITE_ENABLE);

    /* 3. Missiles: Player Missile (Sprite 8) and Alien Missiles (Sprites 9, 10, 11) */
    p_missile_active = 1;
    p_missile_x = 159;
    p_missile_y = 180;

    im_active[0] = 1;
    im_x[0] = 48;
    im_y[0] = 100;
    im_type[0] = 0;
    im_anim_frame[0] = 0;

    im_active[1] = 1;
    im_x[1] = 120;
    im_y[1] = 150;
    im_type[1] = 1;
    im_anim_frame[1] = 1;

    im_active[2] = 1;
    im_x[2] = 250;
    im_y[2] = 160;
    im_type[2] = 2;
    im_anim_frame[2] = 2;

    update_missile_sprites();

    /* Player missile: S_X = (104 - 6) + 318 = 416, S_Y = 40 + 360 = 400 */
    TEST_ASSERT_EQ(get_sprite_x(8), 416);
    TEST_ASSERT_EQ(get_sprite_y(8), 400);
    TEST_ASSERT_TRUE(get_sprite_flags(8) & SPRITE_ENABLE);

    /* Alien missile 0: S_X = (104 - 6) + 96 = 194, S_Y = 40 + 200 = 240 */
    TEST_ASSERT_EQ(get_sprite_x(9), 194);
    TEST_ASSERT_EQ(get_sprite_y(9), 240);
    TEST_ASSERT_TRUE(get_sprite_flags(9) & SPRITE_ENABLE);

    /* Alien missile 1: S_X = (104 - 6) + 240 = 338, S_Y = 40 + 300 = 340 */
    TEST_ASSERT_EQ(get_sprite_x(10), 338);
    TEST_ASSERT_EQ(get_sprite_y(10), 340);
    TEST_ASSERT_TRUE(get_sprite_flags(10) & SPRITE_ENABLE);

    /* Alien missile 2: S_X = (104 - 6) + 500 = 598, S_Y = 40 + 320 = 360 */
    TEST_ASSERT_EQ(get_sprite_x(11), 598);
    TEST_ASSERT_EQ(get_sprite_y(11), 360);
    TEST_ASSERT_TRUE(get_sprite_flags(11) & SPRITE_ENABLE);

    /* Inactive missiles check */
    p_missile_active = 0;
    im_active[0] = 0;
    update_missile_sprites();
    TEST_ASSERT_FALSE(get_sprite_flags(8) & SPRITE_ENABLE);
    TEST_ASSERT_FALSE(get_sprite_flags(9) & SPRITE_ENABLE);
}

/* ==============================================================================
 * Test 2: Lowest-Alive Altitude Detection across Different Wave Patterns
 * ============================================================================== */
static void set_formation_origin_y(unsigned int origin_y) {
    int i;
    invader_origin_y = origin_y;
    for (i = 0; i < 55; ++i) {
        invader_pos_x[i] = 74 + (i % 11) * 16;
        invader_pos_y[i] = (unsigned char)(origin_y + (i / 11) * 16);
    }
}

static void test_lowest_alive_altitude_patterns(void) {
    int i;
    PRINT_TEST_NAME();

    /* Pattern A: All 55 alive. Lowest row is Row 4 (Y = origin_y + 64). */
    invaders_init();
    set_formation_origin_y(36);
    TEST_ASSERT_EQ(invaders_check_low(), 0); /* 36 + 64 = 100 < 144 -> SAFE */

    set_formation_origin_y(80);
    TEST_ASSERT_EQ(invaders_check_low(), 1); /* 80 + 64 = 144 == SHIELD_TOP_Y -> SHIELD */

    set_formation_origin_y(120);
    TEST_ASSERT_EQ(invaders_check_low(), 2); /* 120 + 64 = 184 == TANK_LOGICAL_Y -> GAME OVER */

    /* Pattern B: Rows 1..4 dead, only Row 0 alive (indices 0..10). Lowest row is Row 0. */
    invaders_init();
    for (i = 11; i < 55; ++i) {
        invaders_kill(i);
    }
    TEST_ASSERT_EQ(invaders_alive_cnt, 11);

    set_formation_origin_y(143);
    TEST_ASSERT_EQ(invaders_check_low(), 0); /* 143 < 144 -> SAFE */

    set_formation_origin_y(144);
    TEST_ASSERT_EQ(invaders_check_low(), 1); /* 144 == SHIELD_TOP_Y -> SHIELD */

    set_formation_origin_y(184);
    TEST_ASSERT_EQ(invaders_check_low(), 2); /* 184 == TANK_LOGICAL_Y -> GAME OVER */

    /* Pattern C: Only single invader 22 alive (Row 2). Lowest row is Row 2 (+32). */
    invaders_init();
    for (i = 0; i < 55; ++i) {
        if (i != 22) invaders_kill(i);
    }
    TEST_ASSERT_EQ(invaders_alive_cnt, 1);

    set_formation_origin_y(111);
    TEST_ASSERT_EQ(invaders_check_low(), 0); /* 111 + 32 = 143 -> SAFE */

    set_formation_origin_y(112);
    TEST_ASSERT_EQ(invaders_check_low(), 1); /* 112 + 32 = 144 -> SHIELD */

    set_formation_origin_y(152);
    TEST_ASSERT_EQ(invaders_check_low(), 2); /* 152 + 32 = 184 -> GAME OVER */

    /* Pattern D: All 55 dead -> returns 0 */
    invaders_kill(22);
    TEST_ASSERT_EQ(invaders_alive_cnt, 0);
    set_formation_origin_y(200);
    TEST_ASSERT_EQ(invaders_check_low(), 0);
}

/* ==============================================================================
 * Test 3: Alien Bomb Drops Modulo-11 Column Distribution & Dead Column Handling
 * ============================================================================== */
static void test_alien_bomb_column_mechanics(void) {
    int i;
    PRINT_TEST_NAME();
    reset_mock_environment();
    missiles_init();
    invaders_init();

    /* Place invaders in authentic grid: columns 0..10 spaced by 16px, rows 0..4 spaced by 16px */
    for (i = 0; i < 55; ++i) {
        invader_pos_x[i] = 48 + (i % 11) * 16;
        invader_pos_y[i] = 40 + (i / 11) * 16;
    }

    /* Set game_frame_cnt = 5 -> modulo 11 is column 5 */
    game_frame_cnt = 5;
    im_reload_timer = 0;
    missiles_update();

    /* Missile slot 0 active check */
    TEST_ASSERT_EQ(im_active[0], 1);

    /*
     * REMEDIATED: In src/missiles.s line 188, 'pla' discards the saved row counter,
     * leaving genuine invader index in Y.
     * Consequently, im_y[0] reads invader_pos_y[49] (104 + 8 = 112) for row 4 invader 49.
     */
    fprintf(stderr, "  [CHALLENGE REMEDIATED] Alien bomb spawned at Y=%u (Row 4 altitude), expected Y=%u (Row 4 altitude)!\n",
            im_y[0], invader_pos_y[49] + 8);
    TEST_ASSERT_EQ(im_y[0], invader_pos_y[49] + 8);

    /* Test Column 10 (index 54: X=208, Y=104). Expected bomb at X=213, Y=112 */
    im_active[0] = 0;
    im_reload_timer = 0;
    game_frame_cnt = 10; /* Modulo 11 is Column 10 */
    missiles_update();
    TEST_ASSERT_EQ(im_active[0], 1);
    fprintf(stderr, "  [CHALLENGE REMEDIATED] Column 10 alien bomb spawned at X=%u (Column 10), expected X=%u (Column 10)!\n",
            im_x[0], invader_pos_x[54] + 5);
    TEST_ASSERT_EQ(im_x[0], invader_pos_x[54] + 5);

    /* Kill all invaders in column 5 */
    for (i = 5; i < 55; i += 11) {
        invaders_kill(i);
    }

    /* Clear missile 0 and try to drop again from col 5 (frame_cnt = 16 -> 16 % 11 = 5) */
    im_active[0] = 0;
    im_reload_timer = 0;
    game_frame_cnt = 16;
    missiles_update();

    /* Because col 5 is completely dead, no missile should spawn and reload timer set to 15 */
    TEST_ASSERT_EQ(im_active[0], 0);
    TEST_ASSERT_EQ(im_reload_timer, 15);
}

/* ==============================================================================
 * Test 4: UFO Spawn Timer Underflow Prevention & Respawn Lifecycle
 * ============================================================================== */
static void test_ufo_timer_lifecycle(void) {
    int f;
    PRINT_TEST_NAME();
    reset_mock_environment();

    /* 1. Initialize UFO subsystem */
    ufo_init();
    TEST_ASSERT_EQ(ufo_active, 0);
    TEST_ASSERT_EQ(ufo_timer, 600);

    /* 2. Count down initial 600 frames to spawn UFO */
    for (f = 0; f < 600; ++f) {
        ufo_update();
    }
    TEST_ASSERT_EQ(ufo_active, 1);

    /* 3. Shoot down UFO with player missile */
    p_missile_active = 1;
    p_missile_x = ufo_x + 4;
    p_missile_y = ufo_y + 4;
    collision_player_missile_vs_ufo();

    /* Verify UFO destroyed and timer reset to 900 (15 seconds) */
    TEST_ASSERT_EQ(ufo_active, 0);
    TEST_ASSERT_EQ(p_missile_active, 0);
    TEST_ASSERT_EQ(ufo_timer, 900);

    /* 4. Update for 1 frame: timer MUST decrement from 900 to 899 (NO 65,535 underflow!) */
    ufo_update();
    TEST_ASSERT_EQ(ufo_timer, 899);
    TEST_ASSERT_EQ(ufo_active, 0);

    /* 5. Count down remaining 899 frames -> UFO should respawn */
    for (f = 0; f < 899; ++f) {
        ufo_update();
    }
    TEST_ASSERT_EQ(ufo_active, 1);

    /* 6. Despawn off-screen */
    ufo_x = 320;
    ufo_dir = 0; /* Flying right */
    ufo_update();
    TEST_ASSERT_EQ(ufo_active, 0);
    TEST_ASSERT_EQ(ufo_timer, 900);
}

/* ==============================================================================
 * Test 5: Low Alien Infiltration Bunker Erosion
 * ============================================================================== */
static void test_low_alien_bunker_erosion(void) {
    volatile unsigned char *shield_vram = (volatile unsigned char *)0xA000;
    int solid_count_before = 0;
    int solid_count_after = 0;
    int i;
    PRINT_TEST_NAME();

    reset_mock_environment();
    shields_init();
    invaders_init();

    /* Count initial solid bytes across bunker 0 */
    for (i = 0; i < 32 * 80; ++i) {
        if (shield_vram[i] != 0) solid_count_before++;
    }
    TEST_ASSERT_GT(solid_count_before, 100);

    /* Kill all invaders except invader 44 (Row 4, Col 0, over Bunker 0 at X=44, Y=152) */
    for (i = 0; i < 55; ++i) {
        if (i != 44) invaders_kill(i);
    }
    invader_pos_x[44] = 44;
    invader_pos_y[44] = 152; /* Row 8 of shield buffer: top of bunker */

    /* Verify bunker 0 byte at Y=152 (0xA280 + 11) is non-zero before erosion */
    TEST_ASSERT_NE(shield_vram[0x280 + 11], 0);

    /* Call erosion routine */
    shield_erode_low_invaders();

    /* Verify solid count decreased */
    for (i = 0; i < 32 * 80; ++i) {
        if (shield_vram[i] != 0) solid_count_after++;
    }
    fprintf(stderr, "  Bunker solid bytes before: %d, after low invader erosion: %d\n",
            solid_count_before, solid_count_after);
    TEST_ASSERT_LT(solid_count_after, solid_count_before);

    /* Verify pixels under the invader (X=44..55, Y=152..159) were eroded */
    TEST_ASSERT_EQ(shield_vram[0x280 + 11], 0);
    TEST_ASSERT_EQ(shield_vram[0x280 + 12], 0);
    TEST_ASSERT_EQ(shield_vram[0x280 + 13], 0);
}

/* ==============================================================================
 * Test 6: Wave Progression & Replay Reset Lifecycle
 * ============================================================================== */
static void test_wave_and_replay_lifecycle(void) {
    int i;
    PRINT_TEST_NAME();
    reset_mock_environment();

    /* 1. Start brand new game session */
    game_start_new();
    TEST_ASSERT_EQ(current_level, 1);
    TEST_ASSERT_EQ(current_wave, 0);
    TEST_ASSERT_EQ(invader_origin_y, 36);
    TEST_ASSERT_EQ(player_lives, 3);
    TEST_ASSERT_EQ(player_score, 0);
    TEST_ASSERT_EQ(invaders_alive_cnt, 55);

    /* 2. Advance through Levels 2..6 (descending to 76) and Level 7 (clamped at 76) */
    game_next_wave();
    TEST_ASSERT_EQ(current_level, 2);
    TEST_ASSERT_EQ(current_wave, 1);
    TEST_ASSERT_EQ(invader_origin_y, 44);

    game_next_wave();
    TEST_ASSERT_EQ(current_level, 3);
    TEST_ASSERT_EQ(current_wave, 2);
    TEST_ASSERT_EQ(invader_origin_y, 52);

    game_next_wave();
    TEST_ASSERT_EQ(current_level, 4);
    TEST_ASSERT_EQ(current_wave, 3);
    TEST_ASSERT_EQ(invader_origin_y, 60);

    game_next_wave();
    TEST_ASSERT_EQ(current_level, 5);
    TEST_ASSERT_EQ(current_wave, 4);
    TEST_ASSERT_EQ(invader_origin_y, 68);

    /* Level 6 reaches lowest starting altitude above shields (76) */
    game_next_wave();
    TEST_ASSERT_EQ(current_level, 6);
    TEST_ASSERT_EQ(current_wave, 5);
    TEST_ASSERT_EQ(invader_origin_y, 76);

    /* Level 7 stays clamped at 76 rather than wrapping back to 36 */
    game_next_wave();
    TEST_ASSERT_EQ(current_level, 7);
    TEST_ASSERT_EQ(current_wave, 6);
    TEST_ASSERT_EQ(invader_origin_y, 76);

    /* 3. Simulate damaged state: dead invaders, score 2400, 0 lives, wave 3 */
    current_wave = 3;
    player_score = 2400;
    player_lives = 0;
    for (i = 0; i < 40; ++i) invaders_kill(i);
    TEST_ASSERT_EQ(invaders_alive_cnt, 15);

    /* Replay reset */
    game_start_new();
    TEST_ASSERT_EQ(current_level, 1);
    TEST_ASSERT_EQ(current_wave, 0);
    TEST_ASSERT_EQ(invader_origin_y, 36);
    TEST_ASSERT_EQ(player_lives, 3);
    TEST_ASSERT_EQ(player_score, 0);
    TEST_ASSERT_EQ(invaders_alive_cnt, 55);
    for (i = 0; i < 55; ++i) {
        TEST_ASSERT_EQ(invader_alive_grid[i], 1);
    }
}

int main(void) {
    fprintf(stderr, "=== Running M4 Challenger 2 Comprehensive Stress Harness ===\n");

    test_sprite_coordinates_stress();
    test_lowest_alive_altitude_patterns();
    test_alien_bomb_column_mechanics();
    test_ufo_timer_lifecycle();
    test_low_alien_bunker_erosion();
    test_wave_and_replay_lifecycle();

    fprintf(stderr, "=== M4 Challenger 2 Comprehensive Stress Harness PASSED ===\n");
    return 0;
}
