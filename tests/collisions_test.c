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
    int step;
    PRINT_TEST_NAME();

    setup_test_scene();
    sound_init();
    explosions_init();
    ufo_init();

    /* Force 300-point mystery table entry (game_frame_cnt & 3 == 3) */
    game_frame_cnt = 3;
    ufo_active = 1;
    ufo_x = 120;
    ufo_y = UFO_LOGICAL_Y;

    /* Direct hit on UFO */
    p_missile_active = 1;
    p_missile_x = 124;
    p_missile_y = UFO_LOGICAL_Y + 4;

    collision_player_missile_vs_ufo();

    /* UFO destroyed, missile deactivated, 300 points awarded without truncation */
    TEST_ASSERT_EQ(ufo_active, 0);
    TEST_ASSERT_EQ(p_missile_active, 0);
    TEST_ASSERT_EQ(player_score, 300);

    /* Dedicated UFO explosion SFX & 4-sprite burst spawned */
    TEST_ASSERT_EQ(sfx_ufo_state, 2);
    TEST_ASSERT_EQ(sfx_explosion_timer, 45);
    TEST_ASSERT_EQ(exp_active, 1);
    for (step = 0; step < 4; ++step) {
        TEST_ASSERT_GT(exp_timer[step], 0);
        TEST_ASSERT_EQ(exp_frame[step], 0);
    }
    TEST_ASSERT_NE(((volatile unsigned char *)0xD100)[12 * 8 + 6] & 0x80, 0);
    TEST_ASSERT_EQ(((volatile unsigned char *)0xD100)[12 * 8 + 4], 146);

    /* Mystery popup rendered "300" at clamped column (120 >> 3 = 15) */
    TEST_ASSERT_EQ(ufo_score_idx, 3);
    TEST_ASSERT_EQ(ufo_score_col, 15);
    TEST_ASSERT_EQ(ufo_score_timer, 60);
    TEST_ASSERT_EQ(str_ufo_popup[0], '3');
    TEST_ASSERT_EQ(str_ufo_popup[1], '0');
    TEST_ASSERT_EQ(str_ufo_popup[2], '0');

    /* Tick 60 UFO updates: popup erases back to spaces when timer expires */
    for (step = 0; step < 60; ++step) {
        ufo_update();
    }
    TEST_ASSERT_EQ(ufo_score_timer, 0);
    TEST_ASSERT_EQ(str_ufo_popup[0], ' ');
    TEST_ASSERT_EQ(str_ufo_popup[1], ' ');
    TEST_ASSERT_EQ(str_ufo_popup[2], ' ');

    /* Tick burst through completion: frames advance and exp_active clears */
    for (step = 0; step < 50; ++step) {
        explosions_update();
    }
    TEST_ASSERT_EQ(exp_active, 0);
    TEST_ASSERT_EQ(((volatile unsigned char *)0xD100)[12 * 8 + 6] & 0x80, 0);
}

static void test_ufo_explosion_edge_clipping(void) {
    int step;
    PRINT_TEST_NAME();

    setup_test_scene();
    explosions_init();
    ufo_init();

    /* UFO hit near left playfield edge (X = 2) */
    game_frame_cnt = 0; /* 50 pts */
    ufo_active = 1;
    ufo_x = 2;
    ufo_y = UFO_LOGICAL_Y;
    p_missile_active = 1;
    p_missile_x = 4;
    p_missile_y = UFO_LOGICAL_Y + 2;

    collision_player_missile_vs_ufo();
    TEST_ASSERT_EQ(ufo_score_col, 1);
    TEST_ASSERT_EQ(str_ufo_popup[0], ' ');
    TEST_ASSERT_EQ(str_ufo_popup[1], '5');
    TEST_ASSERT_EQ(str_ufo_popup[2], '0');

    /* Within 4 updates, leftward particle 0 crosses X < 0 and terminates immediately */
    for (step = 0; step < 4; ++step) {
        explosions_update();
    }
    TEST_ASSERT_EQ(exp_timer[0], 0);
    TEST_ASSERT_EQ(exp_frame[0], 0xFF);
    /* Rightward particle 3 remains alive and moving in bounds */
    TEST_ASSERT_GT(exp_timer[3], 0);
    TEST_ASSERT_EQ(exp_x_hi[3], 0);

    /* Wave reset clears active popup and burst immediately */
    game_next_wave();
    TEST_ASSERT_EQ(ufo_score_timer, 0);
    TEST_ASSERT_EQ(str_ufo_popup[1], ' ');
    TEST_ASSERT_EQ(exp_active, 0);
}

static void test_invader_missile_vs_player_tank(void) {
    int step;
    int slot;
    unsigned char saved_cursor;
    unsigned char saved_inv0_x;
    unsigned int saved_ufo_timer;
    unsigned char saw_upward_arc = 0;
    PRINT_TEST_NAME();

    setup_test_scene();
    sound_init();
    explosions_init();
    ufo_init();
    hud_update_lives();
    TEST_ASSERT_EQ(str_lives[0], '3');

    /* Active player laser, second invader missile, active UFO + popup before hit */
    p_missile_active = 1;
    p_missile_x = 150;
    p_missile_y = 120;
    im_active[1] = 1;
    im_x[1] = 200;
    im_y[1] = 100;
    ufo_active = 1;
    ufo_x = 80;
    sfx_start_ufo();
    ufo_score_timer = 45;
    str_ufo_popup[0] = '1';
    str_ufo_popup[1] = '0';
    str_ufo_popup[2] = '0';

    /* Bomb 0 directly hits player tank at (100, TANK_LOGICAL_Y) */
    im_active[0] = 1;
    im_x[0] = 104;
    im_y[0] = TANK_LOGICAL_Y + 4;

    collision_invader_missiles_vs_player();

    /* Player killed, lives & HUD immediately updated, all projectiles + UFO + popup cleared */
    TEST_ASSERT_EQ(player_alive, 0);
    TEST_ASSERT_EQ(player_lives, INITIAL_LIVES - 1);
    TEST_ASSERT_EQ(player_die_timer, 70);
    TEST_ASSERT_EQ(str_lives[0], '2');
    TEST_ASSERT_EQ(p_missile_active, 0);
    TEST_ASSERT_EQ(im_active[0], 0);
    TEST_ASSERT_EQ(im_active[1], 0);
    TEST_ASSERT_EQ(im_active[2], 0);
    TEST_ASSERT_EQ(ufo_active, 0);
    TEST_ASSERT_EQ(sfx_ufo_state, 0);
    TEST_ASSERT_EQ(ufo_score_timer, 0);
    TEST_ASSERT_EQ(str_ufo_popup[0], ' ');

    /* 4-sprite tank explosion burst spawned on Frame 0 */
    TEST_ASSERT_EQ(exp_active, 2);
    for (slot = 0; slot < 4; ++slot) {
        TEST_ASSERT_GT(exp_timer[slot], 0);
        TEST_ASSERT_EQ(exp_frame[slot], 0);
    }
    TEST_ASSERT_NE(((volatile unsigned char *)0xD100)[12 * 8 + 6] & 0x80, 0);
    TEST_ASSERT_EQ(((volatile unsigned char *)0xD100)[12 * 8 + 4], 162);

    /* Step 69 frozen gameplay frames: invaders & UFO timer stay frozen while tank burst arcs & clamps */
    game_state = 1;
    saved_cursor = invader_cursor;
    saved_inv0_x = invader_pos_x[0];
    saved_ufo_timer = ufo_timer;
    for (step = 0; step < 69; ++step) {
        game_step_playing();
        TEST_ASSERT_EQ(player_alive, 0);
        TEST_ASSERT_EQ(invader_cursor, saved_cursor);
        TEST_ASSERT_EQ(invader_pos_x[0], saved_inv0_x);
        TEST_ASSERT_EQ(ufo_timer, saved_ufo_timer);
        if (exp_active == 2) {
            for (slot = 0; slot < 4; ++slot) {
                if (exp_timer[slot] > 0) {
                    if (exp_y_lo[slot] < TANK_LOGICAL_Y - 6) {
                        saw_upward_arc = 1;
                    }
                    TEST_ASSERT_LE(exp_y_lo[slot], TANK_LOGICAL_Y);
                }
            }
        }
    }
    TEST_ASSERT_TRUE(saw_upward_arc);
    TEST_ASSERT_EQ(exp_active, 0);
    TEST_ASSERT_EQ(player_die_timer, 1);

    /* 70th frame: player_die_timer reaches 0 and tank respawns */
    game_step_playing();
    TEST_ASSERT_EQ(player_die_timer, 0);
    TEST_ASSERT_EQ(player_alive, 1);
    TEST_ASSERT_EQ(game_state, 1);
}

static void test_final_life_and_infiltration_explosion_before_game_over(void) {
    int step;
    PRINT_TEST_NAME();

    /* 1. Final life lost to invader missile: full 70-tick tank burst before Game Over */
    game_start_new();
    highscore_init();
    game_state = 1;
    player_lives = 1;
    player_score = 0;
    im_active[0] = 1;
    im_x[0] = player_x + 4;
    im_y[0] = TANK_LOGICAL_Y + 2;

    game_step_playing();
    TEST_ASSERT_EQ(player_alive, 0);
    TEST_ASSERT_EQ(player_lives, 0);
    TEST_ASSERT_EQ(str_lives[0], '0');
    TEST_ASSERT_EQ(player_die_timer, 70);
    TEST_ASSERT_EQ(exp_active, 2);
    TEST_ASSERT_EQ(game_state, 1);

    for (step = 0; step < 69; ++step) {
        game_step_playing();
        TEST_ASSERT_EQ(game_state, 1);
    }
    TEST_ASSERT_EQ(exp_active, 0);
    game_step_playing();
    TEST_ASSERT_NE(game_state, 1);

    /* 2. Invader infiltration (Y >= 184): zeroes lives, explodes tank for 70 ticks before Game Over */
    game_start_new();
    highscore_init();
    game_state = 1;
    player_lives = 3;
    player_score = 0;
    invader_pos_y[54] = TANK_LOGICAL_Y;

    game_step_playing();
    TEST_ASSERT_EQ(player_alive, 0);
    TEST_ASSERT_EQ(player_lives, 0);
    TEST_ASSERT_EQ(str_lives[0], '0');
    TEST_ASSERT_EQ(player_die_timer, 70);
    TEST_ASSERT_EQ(exp_active, 2);
    TEST_ASSERT_EQ(game_state, 1);

    for (step = 0; step < 69; ++step) {
        game_step_playing();
        TEST_ASSERT_EQ(game_state, 1);
    }
    game_step_playing();
    TEST_ASSERT_NE(game_state, 1);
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
    test_ufo_explosion_edge_clipping();
    test_invader_missile_vs_player_tank();
    test_final_life_and_infiltration_explosion_before_game_over();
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
