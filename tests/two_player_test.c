/*
 * SPDX-License-Identifier: MIT
 * tests/two_player_test.c - Joystick GPIO Routing & 2-Player Mode Unit Tests
 */

#include "test.h"

#define INPUT_LEFT      0x01
#define INPUT_RIGHT     0x02
#define INPUT_FIRE      0x04
#define INPUT_ESC       0x08
#define INPUT_ENTER     0x10

#define JOY1_GPIO_IN    (*(volatile unsigned char *)0xDA11)
#define JOY2_GPIO_IN    (*(volatile unsigned char *)0xDB11)
#define KBD_FIFO_LEVEL  (*(volatile unsigned char *)0xD080)
#define KBD_FIFO_DATA   (*(volatile unsigned char *)0xD081)
#define KBD_MATRIX_LEFT (*(volatile unsigned char *)0xD08C)

static void run_death_explosion(void) {
    unsigned char i;
    player_kill();
    ASSERT_EQ(player_alive, 0);
    ASSERT_EQ(player_die_timer, 70);
    /* Run 70 frames of active gameplay so player_die_timer counts down to 0 */
    for (i = 0; i < 70; ++i) {
        game_step_playing();
    }
}

/* 1. VC83 Atari Joystick GPIO polling & active-player routing */
static void test_vc83_joystick_gpio_routing(void) {
    PRINT_TEST_NAME();
    reset_mock_environment();

    /* Idle high ($FF): no inputs */
    active_player = 0;
    JOY1_GPIO_IN = 0xFF;
    JOY2_GPIO_IN = 0xFF;
    ASSERT_EQ(hal_read_input(), 0);

    /* Player 1 active: Joy 1 Left (bit 2 = 0), Right (bit 3 = 0), Fire (bit 4 = 0) */
    JOY1_GPIO_IN = (unsigned char)(~0x04);
    ASSERT_EQ(hal_read_input(), INPUT_LEFT);

    JOY1_GPIO_IN = (unsigned char)(~0x08);
    ASSERT_EQ(hal_read_input(), INPUT_RIGHT);

    JOY1_GPIO_IN = (unsigned char)(~0x10);
    ASSERT_EQ(hal_read_input(), INPUT_FIRE);

    /* Player 1 active: Joy 2 deflections are ignored */
    JOY1_GPIO_IN = 0xFF;
    JOY2_GPIO_IN = (unsigned char)(~(0x04 | 0x10));
    ASSERT_EQ(hal_read_input(), 0);

    /* Player 2 active: Joy 2 controls active, Joy 1 ignored */
    active_player = 1;
    JOY1_GPIO_IN = (unsigned char)(~(0x08 | 0x10));
    JOY2_GPIO_IN = (unsigned char)(~0x04);
    ASSERT_EQ(hal_read_input(), INPUT_LEFT);

    /* Keyboard OR'd with active player's joystick */
    KBD_MATRIX_LEFT = 0x04; /* Right Arrow in VC83 keyboard matrix ($D08C bit 2) */
    JOY2_GPIO_IN = (unsigned char)(~0x10); /* Joy 2 Fire */
    ASSERT_EQ(hal_read_input(), (INPUT_RIGHT | INPUT_FIRE));
    KBD_MATRIX_LEFT = 0x00;
}

/* 2. Title screen 1P/2P selection via joystick and keyboard */
static void test_title_mode_selection(void) {
    PRINT_TEST_NAME();
    reset_mock_environment();

    title_screen_init();
    ASSERT_EQ(num_players, 1);
    ASSERT_EQ(active_player, 0);

    /* Press '2' key via keyboard FIFO */
    KBD_FIFO_LEVEL = 1;
    KBD_FIFO_DATA = '2';
    title_screen_update();
    ASSERT_EQ(num_players, 2);
    KBD_FIFO_LEVEL = 0;

    /* Press '1' key via keyboard FIFO */
    KBD_FIFO_LEVEL = 1;
    KBD_FIFO_DATA = '1';
    title_screen_update();
    ASSERT_EQ(num_players, 1);
    KBD_FIFO_LEVEL = 0;

    /* Clear debounce and toggle with Joystick 1 Right */
    key_debounce[0] = 0;
    JOY1_GPIO_IN = (unsigned char)(~0x08);
    title_screen_update();
    ASSERT_EQ(num_players, 2);

    /* Start 2-player game with Joystick 1 Fire */
    JOY1_GPIO_IN = (unsigned char)(~0x10);
    title_screen_update();
    ASSERT_EQ(game_state, 1);
    ASSERT_EQ(num_players, 2);
    ASSERT_EQ(active_player, 0);
    ASSERT_EQ(strcmp(str_level_banner, "PLAYER 1 - LEVEL 1"), 0);
}

/* 3. Two-player state isolation (scores, lives, invaders, shields, banners) and turn switching */
static void test_two_player_isolation_and_turn_switch(void) {
    volatile unsigned char *shield_mem = (volatile unsigned char *)0xA000;
    unsigned char p1_eroded_byte;
    unsigned char i;

    PRINT_TEST_NAME();
    reset_mock_environment();

    num_players = 2;
    game_start_playing();
    ASSERT_EQ(active_player, 0);
    ASSERT_EQ(player_lives, 3);
    ASSERT_EQ(invaders_alive_cnt, 55);
    ASSERT_EQ(strcmp(str_level_banner, "PLAYER 1 - LEVEL 1"), 0);

    /* Expire initial 90-frame banner */
    for (i = 0; i < LEVEL_INTRO_FRAMES; ++i) {
        game_step_playing();
    }
    ASSERT_EQ(level_intro_timer, 0);

    /* Player 1 kills 2 invaders, scores 50 points, and erodes bunker 0 */
    invaders_kill(0);
    invaders_kill(1);
    player_score = 50;
    hud_update_score();
    ASSERT_EQ(p1_score, 50);
    ASSERT_EQ(p2_score, 0);
    ASSERT_EQ(invaders_alive_cnt, 53);

    /* Erode a solid byte inside bunker 0 (row 12 = offset $03C0, col 12) */
    ASSERT_NE(shield_mem[0x03C0 + 12], 0x00);
    shield_mem[0x03C0 + 12] = 0x00;
    p1_eroded_byte = shield_mem[0x03C0 + 12];
    ASSERT_EQ(p1_eroded_byte, 0x00);

    /* Player 1 dies -> 70-tick explosion -> switches to Player 2 */
    run_death_explosion();
    ASSERT_EQ(game_state, 1);
    ASSERT_EQ(active_player, 1);
    ASSERT_EQ(player_lives, 3);
    ASSERT_EQ(player_score, 0);
    ASSERT_EQ(p1_score, 50);
    ASSERT_EQ(p2_score, 0);
    ASSERT_EQ(invaders_alive_cnt, 55);
    ASSERT_EQ(invader_alive_grid[0], 1);
    ASSERT_EQ(invader_alive_grid[1], 1);
    /* Player 2's bunker 0 must still be pristine (non-zero) */
    ASSERT_NE(shield_mem[0x03C0 + 12], 0x00);
    /* Player 2's first turn on Level 1 shows "PLAYER 2 - LEVEL 1" */
    ASSERT_EQ(strcmp(str_level_banner, "PLAYER 2 - LEVEL 1"), 0);
    ASSERT_EQ(level_intro_timer, LEVEL_INTRO_FRAMES);

    /* Expire Player 2's banner */
    for (i = 0; i < LEVEL_INTRO_FRAMES; ++i) {
        game_step_playing();
    }

    /* Player 2 scores 100 points and kills invader 54 */
    invaders_kill(54);
    player_score = 100;
    hud_update_score();
    ASSERT_EQ(p1_score, 50);
    ASSERT_EQ(p2_score, 100);

    /* Player 2 dies -> switches back to Player 1 */
    run_death_explosion();
    ASSERT_EQ(game_state, 1);
    ASSERT_EQ(active_player, 0);
    ASSERT_EQ(player_lives, 2);
    ASSERT_EQ(player_score, 50);
    ASSERT_EQ(invaders_alive_cnt, 53);
    ASSERT_EQ(invader_alive_grid[0], 0);
    ASSERT_EQ(invader_alive_grid[1], 0);
    ASSERT_EQ(invader_alive_grid[54], 1);
    /* Player 1's eroded bunker byte is restored */
    ASSERT_EQ(shield_mem[0x03C0 + 12], 0x00);
    /* Mid-wave resume banner shows "PLAYER 1" */
    ASSERT_EQ(strcmp(str_level_banner, "PLAYER 1"), 0);
}

/* 4. Solo continuation after one player reaches 0 lives */
static void test_two_player_solo_continuation(void) {
    unsigned char i;

    PRINT_TEST_NAME();
    reset_mock_environment();

    num_players = 2;
    game_start_playing();
    for (i = 0; i < LEVEL_INTRO_FRAMES; ++i) {
        game_step_playing();
    }

    /* Eliminate Player 1 on final life while Player 2 still has 3 lives */
    player_lives = 1;
    run_death_explosion();
    ASSERT_EQ(game_state, 1);
    ASSERT_EQ(active_player, 1);
    ASSERT_EQ(player_lives, 3);

    /* Expire Player 2's banner */
    for (i = 0; i < LEVEL_INTRO_FRAMES; ++i) {
        game_step_playing();
    }

    /* Player 2 loses a life -> P1 has 0 lives so P2 continues solo without switching */
    run_death_explosion();
    ASSERT_EQ(game_state, 1);
    ASSERT_EQ(active_player, 1);
    ASSERT_EQ(player_lives, 2);
    ASSERT_EQ(player_alive, 1);
}

/* 5. End-of-game high-score qualification: both qualify, only P2 qualifies, neither qualifies */
static void test_two_player_highscore_flows(void) {
    unsigned char i;

    PRINT_TEST_NAME();

    /* Case A: Both players qualify */
    reset_mock_environment();
    highscore_init();
    num_players = 2;
    game_start_playing();
    for (i = 0; i < LEVEL_INTRO_FRAMES; ++i) game_step_playing();

    /* P1 gets 5500, loses last life -> switches to P2 */
    player_score = 5500;
    hud_update_score();
    player_lives = 1;
    run_death_explosion();
    ASSERT_EQ(active_player, 1);
    for (i = 0; i < LEVEL_INTRO_FRAMES; ++i) game_step_playing();

    /* P2 gets 7500, loses last life -> match ends -> P1 enters initials first */
    player_score = 7500;
    hud_update_score();
    player_lives = 1;
    run_death_explosion();

    ASSERT_EQ(game_state, 2);
    ASSERT_EQ(active_player, 0);
    ASSERT_EQ(hiscore_player_idx, 0);
    ASSERT_EQ(player_score, 5500);

    /* Commit P1 initials -> advances to P2 initials */
    player_initials[0] = 'P';
    player_initials[1] = '1';
    player_initials[2] = 'A';
    highscore_insert(hiscore_rank);
    game_hiscore_continue();

    ASSERT_EQ(game_state, 2);
    ASSERT_EQ(active_player, 1);
    ASSERT_EQ(hiscore_player_idx, 1);
    ASSERT_EQ(player_score, 7500);

    /* Commit P2 initials -> returns to Title Screen */
    player_initials[0] = 'P';
    player_initials[1] = '2';
    player_initials[2] = 'B';
    highscore_insert(hiscore_rank);
    game_hiscore_continue();

    ASSERT_EQ(game_state, 0);
    ASSERT_EQ(active_player, 0);

    /* Case B: Only Player 2 qualifies */
    reset_mock_environment();
    highscore_init();
    num_players = 2;
    game_start_playing();
    for (i = 0; i < LEVEL_INTRO_FRAMES; ++i) game_step_playing();

    player_score = 200;
    hud_update_score();
    player_lives = 1;
    run_death_explosion();
    for (i = 0; i < LEVEL_INTRO_FRAMES; ++i) game_step_playing();

    player_score = 4500;
    hud_update_score();
    player_lives = 1;
    run_death_explosion();

    ASSERT_EQ(game_state, 2);
    ASSERT_EQ(active_player, 1);
    ASSERT_EQ(hiscore_player_idx, 1);
    ASSERT_EQ(player_score, 4500);

    /* Case C: Neither qualifies -> Game Over (State 3) */
    reset_mock_environment();
    highscore_init();
    num_players = 2;
    game_start_playing();
    for (i = 0; i < LEVEL_INTRO_FRAMES; ++i) game_step_playing();

    player_score = 100;
    hud_update_score();
    player_lives = 1;
    run_death_explosion();
    for (i = 0; i < LEVEL_INTRO_FRAMES; ++i) game_step_playing();

    player_score = 200;
    hud_update_score();
    player_lives = 1;
    run_death_explosion();

    ASSERT_EQ(game_state, 3);
    ASSERT_EQ(active_player, 0);
}

int main(void) {
    printf("=== Running Joystick & Two-Player Mode Tests ===\n");
    test_vc83_joystick_gpio_routing();
    test_title_mode_selection();
    test_two_player_isolation_and_turn_switch();
    test_two_player_solo_continuation();
    test_two_player_highscore_flows();
    printf("=== Joystick & Two-Player Mode Tests Complete: ALL PASSED ===\n");
    return 0;
}
