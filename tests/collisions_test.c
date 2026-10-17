/*
 * tests/collisions_test.c - Subsystem 2: Collisions Subsystem
 * Tests hitbox & pixel collisions:
 * - Player missile vs Invaders
 * - Player missile vs Shields
 * - Player missile vs Mystery UFO
 * - Invader missiles vs Player tank
 * - Invader missiles vs Shields
 * - Mid-air missile vs missile collisions
 */

#include "test.h"

static void setup_test_scene(void) {
    int i;
    reset_mock_environment();
    invaders_init();

    player_x = 100;
    player_y = TANK_LOGICAL_Y;
    player_alive = 1;
    player_lives = INITIAL_LIVES;
    player_score = 0;

    p_missile_active = 0;
    p_missile_x = 0;
    p_missile_y = 0;

    for (i = 0; i < 3; ++i) {
        im_active[i] = 0;
        im_x[i] = 0;
        im_y[i] = 0;
    }

    ufo_active = 0;
    ufo_x = 0;
    ufo_y = UFO_LOGICAL_Y;
}

static void test_player_missile_vs_invader_hit(void) {
    PRINT_TEST_NAME();

    setup_test_scene();

    /* Position invader 0 at (50, 50) */
    invader_pos_x[0] = 50;
    invader_pos_y[0] = 50;
    invader_alive_grid[0] = 1;

    /* Fire player missile directly into invader 0 hitbox */
    p_missile_active = 1;
    p_missile_x = 54;
    p_missile_y = 52;

    collision_player_missile_vs_invaders();

    /* Missile should be deactivated and invader 0 killed */
    TEST_ASSERT_EQ(p_missile_active, 0);
    TEST_ASSERT_EQ(invader_alive_grid[0], 0);
    TEST_ASSERT_EQ(invaders_alive_cnt, 54);
}

static void test_player_missile_vs_invader_miss(void) {
    PRINT_TEST_NAME();

    setup_test_scene();

    /* Position invader 0 at (50, 50) */
    invader_pos_x[0] = 50;
    invader_pos_y[0] = 50;
    invader_alive_grid[0] = 1;

    /* Missile clearly misses */
    p_missile_active = 1;
    p_missile_x = 150;
    p_missile_y = 50;

    collision_player_missile_vs_invaders();

    /* Missile should remain active and invader alive */
    TEST_ASSERT_EQ(p_missile_active, 1);
    TEST_ASSERT_EQ(invader_alive_grid[0], 1);
    TEST_ASSERT_EQ(invaders_alive_cnt, 55);
}

static void test_player_missile_vs_dead_invader(void) {
    PRINT_TEST_NAME();

    setup_test_scene();

    /* Invader 0 is already dead */
    invader_pos_x[0] = 50;
    invader_pos_y[0] = 50;
    invaders_kill(0);

    /* Missile flies right through its position */
    p_missile_active = 1;
    p_missile_x = 54;
    p_missile_y = 52;

    collision_player_missile_vs_invaders();

    /* No collision should register */
    TEST_ASSERT_EQ(p_missile_active, 1);
    TEST_ASSERT_EQ(invaders_alive_cnt, 54);
}

static void test_player_missile_vs_ufo(void) {
    PRINT_TEST_NAME();

    setup_test_scene();

    /* UFO flying across top */
    ufo_active = 1;
    ufo_x = 120;
    ufo_y = UFO_LOGICAL_Y;

    /* Direct hit on UFO */
    p_missile_active = 1;
    p_missile_x = 124;
    p_missile_y = UFO_LOGICAL_Y + 4;

    collision_player_missile_vs_ufo();

    /* UFO destroyed and missile deactivated */
    TEST_ASSERT_EQ(ufo_active, 0);
    TEST_ASSERT_EQ(p_missile_active, 0);
    TEST_ASSERT_GT(player_score, 0);
}

static void test_invader_missile_vs_player_tank(void) {
    PRINT_TEST_NAME();

    setup_test_scene();

    /* Bomb 0 directly hits player tank at (100, TANK_LOGICAL_Y) */
    im_active[0] = 1;
    im_x[0] = 104;
    im_y[0] = TANK_LOGICAL_Y + 4;

    collision_invader_missiles_vs_player();

    /* Player should be killed, lives decremented, bomb consumed */
    TEST_ASSERT_EQ(im_active[0], 0);
    TEST_ASSERT_EQ(player_alive, 0);
    TEST_ASSERT_EQ(player_lives, INITIAL_LIVES - 1);
}

static void test_missile_vs_missile_midair(void) {
    PRINT_TEST_NAME();

    setup_test_scene();

    /* Player missile rising */
    p_missile_active = 1;
    p_missile_x = 80;
    p_missile_y = 110;

    /* Invader missile falling into same hitbox */
    im_active[1] = 1;
    im_x[1] = 81;
    im_y[1] = 111;

    collision_missile_vs_missile();

    /* Mid-air collision: both destroyed */
    TEST_ASSERT_EQ(p_missile_active, 0);
    TEST_ASSERT_EQ(im_active[1], 0);
}

static void test_player_missile_vs_shields_collision(void) {
    PRINT_TEST_NAME();

    setup_test_scene();
    shields_init();

    /* Set up solid bunker pixel in shield VRAM at (60, 150) */
    *(volatile unsigned char *)(0xA000 + (150 - SHIELD_TOP_Y) * 80 + (60 / 4)) = 0xFF;

    p_missile_active = 1;
    p_missile_x = 60;
    p_missile_y = 150;

    collision_player_missile_vs_shields();

    /* Missile should be consumed by shield */
    TEST_ASSERT_EQ(p_missile_active, 0);
}

static void test_2px_missile_invader_bounds(void) {
    PRINT_TEST_NAME();

    /* 1. Left graze: invader at 50, missile at 49 (shaft at 49..50 touches pixel 50) */
    setup_test_scene();
    invader_pos_x[0] = 50;
    invader_pos_y[0] = 50;
    invader_alive_grid[0] = 1;
    p_missile_active = 1;
    p_missile_x = 49;
    p_missile_y = 52;
    collision_player_missile_vs_invaders();
    TEST_ASSERT_EQ(p_missile_active, 0);
    TEST_ASSERT_EQ(invader_alive_grid[0], 0);

    /* 2. Right graze: invader at 50 (width 12 -> 50..61), missile at 61 (shaft at 61..62 touches 61) */
    setup_test_scene();
    invader_pos_x[0] = 50;
    invader_pos_y[0] = 50;
    invader_alive_grid[0] = 1;
    p_missile_active = 1;
    p_missile_x = 61;
    p_missile_y = 52;
    collision_player_missile_vs_invaders();
    TEST_ASSERT_EQ(p_missile_active, 0);
    TEST_ASSERT_EQ(invader_alive_grid[0], 0);

    /* 3. Left miss: missile at 48 (shaft at 48..49 completely to left of 50) */
    setup_test_scene();
    invader_pos_x[0] = 50;
    invader_pos_y[0] = 50;
    invader_alive_grid[0] = 1;
    p_missile_active = 1;
    p_missile_x = 48;
    p_missile_y = 52;
    collision_player_missile_vs_invaders();
    TEST_ASSERT_EQ(p_missile_active, 1);
    TEST_ASSERT_EQ(invader_alive_grid[0], 1);

    /* 4. Right miss: missile at 62 (shaft at 62..63 completely to right of 61) */
    setup_test_scene();
    invader_pos_x[0] = 50;
    invader_pos_y[0] = 50;
    invader_alive_grid[0] = 1;
    p_missile_active = 1;
    p_missile_x = 62;
    p_missile_y = 52;
    collision_player_missile_vs_invaders();
    TEST_ASSERT_EQ(p_missile_active, 1);
    TEST_ASSERT_EQ(invader_alive_grid[0], 1);
}

static void test_2px_missile_ufo_bounds(void) {
    PRINT_TEST_NAME();

    /* 1. Left graze: UFO at 100 (width 16 -> 100..115), missile at 99 */
    setup_test_scene();
    ufo_active = 1;
    ufo_x = 100;
    ufo_y = UFO_LOGICAL_Y;
    p_missile_active = 1;
    p_missile_x = 99;
    p_missile_y = UFO_LOGICAL_Y + 4;
    collision_player_missile_vs_ufo();
    TEST_ASSERT_EQ(ufo_active, 0);
    TEST_ASSERT_EQ(p_missile_active, 0);

    /* 2. Right graze: missile at 115 */
    setup_test_scene();
    ufo_active = 1;
    ufo_x = 100;
    ufo_y = UFO_LOGICAL_Y;
    p_missile_active = 1;
    p_missile_x = 115;
    p_missile_y = UFO_LOGICAL_Y + 4;
    collision_player_missile_vs_ufo();
    TEST_ASSERT_EQ(ufo_active, 0);
    TEST_ASSERT_EQ(p_missile_active, 0);

    /* 3. Left miss: missile at 98 */
    setup_test_scene();
    ufo_active = 1;
    ufo_x = 100;
    ufo_y = UFO_LOGICAL_Y;
    p_missile_active = 1;
    p_missile_x = 98;
    p_missile_y = UFO_LOGICAL_Y + 4;
    collision_player_missile_vs_ufo();
    TEST_ASSERT_EQ(ufo_active, 1);
    TEST_ASSERT_EQ(p_missile_active, 1);

    /* 4. Right miss: missile at 116 */
    setup_test_scene();
    ufo_active = 1;
    ufo_x = 100;
    ufo_y = UFO_LOGICAL_Y;
    p_missile_active = 1;
    p_missile_x = 116;
    p_missile_y = UFO_LOGICAL_Y + 4;
    collision_player_missile_vs_ufo();
    TEST_ASSERT_EQ(ufo_active, 1);
    TEST_ASSERT_EQ(p_missile_active, 1);
}

static void test_2px_missile_player_tank_bounds(void) {
    PRINT_TEST_NAME();

    /* 1. Left graze: Player tank at 100 (width 16 -> 100..115), bomb at 99 */
    setup_test_scene();
    im_active[0] = 1;
    im_x[0] = 99;
    im_y[0] = TANK_LOGICAL_Y + 4;
    collision_invader_missiles_vs_player();
    TEST_ASSERT_EQ(im_active[0], 0);
    TEST_ASSERT_EQ(player_alive, 0);

    /* 2. Right graze: bomb at 115 */
    setup_test_scene();
    im_active[0] = 1;
    im_x[0] = 115;
    im_y[0] = TANK_LOGICAL_Y + 4;
    collision_invader_missiles_vs_player();
    TEST_ASSERT_EQ(im_active[0], 0);
    TEST_ASSERT_EQ(player_alive, 0);

    /* 3. Left miss: bomb at 98 */
    setup_test_scene();
    im_active[0] = 1;
    im_x[0] = 98;
    im_y[0] = TANK_LOGICAL_Y + 4;
    collision_invader_missiles_vs_player();
    TEST_ASSERT_EQ(im_active[0], 1);
    TEST_ASSERT_EQ(player_alive, 1);

    /* 4. Right miss: bomb at 116 */
    setup_test_scene();
    im_active[0] = 1;
    im_x[0] = 116;
    im_y[0] = TANK_LOGICAL_Y + 4;
    collision_invader_missiles_vs_player();
    TEST_ASSERT_EQ(im_active[0], 1);
    TEST_ASSERT_EQ(player_alive, 1);
}

static void test_2px_missile_vs_missile_overlap(void) {
    PRINT_TEST_NAME();

    /* Overlap case 1: player at 80 (80..81), bomb at 81 (81..82) -> overlap at 81 */
    setup_test_scene();
    p_missile_active = 1;
    p_missile_x = 80;
    p_missile_y = 110;
    im_active[0] = 1;
    im_x[0] = 81;
    im_y[0] = 110;
    collision_missile_vs_missile();
    TEST_ASSERT_EQ(p_missile_active, 0);
    TEST_ASSERT_EQ(im_active[0], 0);

    /* Overlap case 2: player at 81 (81..82), bomb at 80 (80..81) -> overlap at 81 */
    setup_test_scene();
    p_missile_active = 1;
    p_missile_x = 81;
    p_missile_y = 110;
    im_active[0] = 1;
    im_x[0] = 80;
    im_y[0] = 110;
    collision_missile_vs_missile();
    TEST_ASSERT_EQ(p_missile_active, 0);
    TEST_ASSERT_EQ(im_active[0], 0);

    /* Miss case: player at 80 (80..81), bomb at 82 (82..83) -> gap at 81 */
    setup_test_scene();
    p_missile_active = 1;
    p_missile_x = 80;
    p_missile_y = 110;
    im_active[0] = 1;
    im_x[0] = 82;
    im_y[0] = 110;
    collision_missile_vs_missile();
    TEST_ASSERT_EQ(p_missile_active, 1);
    TEST_ASSERT_EQ(im_active[0], 1);
}

static void test_2px_missile_shield_column_alignment(void) {
    PRINT_TEST_NAME();

    setup_test_scene();
    shields_init();

    /* Solid pixel at column 60 only */
    *(volatile unsigned char *)(0xA000 + (150 - SHIELD_TOP_Y) * 80 + (60 / 4)) = 0xC0; /* pixel 60 is solid */

    /* Missile at 59: shaft at 59..60 touches pixel 60 */
    p_missile_active = 1;
    p_missile_x = 59;
    p_missile_y = 150;
    collision_player_missile_vs_shields();
    TEST_ASSERT_EQ(p_missile_active, 0);
}

int main(void) {
    fprintf(stderr, "=== Running Subsystem 2: Collisions Tests ===\n");

    test_player_missile_vs_invader_hit();
    test_player_missile_vs_invader_miss();
    test_player_missile_vs_dead_invader();
    test_player_missile_vs_ufo();
    test_invader_missile_vs_player_tank();
    test_missile_vs_missile_midair();
    test_player_missile_vs_shields_collision();
    test_2px_missile_invader_bounds();
    test_2px_missile_ufo_bounds();
    test_2px_missile_player_tank_bounds();
    test_2px_missile_vs_missile_overlap();
    test_2px_missile_shield_column_alignment();

    fprintf(stderr, "=== Subsystem 2: Collisions Tests Complete ===\n");
    return 0;
}
