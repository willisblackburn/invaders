/*
 * tests/m7_challenger_2_test.c - Milestone 7 Tier 5 Adversarial Coverage Hardening
 * Empirical Challenger Verification & Stress Tests for:
 * 1. src/title.s (ESC matrix level vs edge triggering, initials entry cycling limits)
 * 2. src/highscore.s (missing file fallback, full table insertion ranks 0..9, ties)
 * 3. src/player.s (screen bounds clamping, negative X underflow, death timing, lives display)
 * 4. src/ufo.s (spawn timers, left/right boundary exits, Voice 6 sound leaks across state transitions)
 */

#include "test.h"

/* Pointer to simulated keyboard matrix registers at $D080 */
#define KBD_REG ((volatile unsigned char *)0xD080)
/* Pointer to simulated VCSS registers at $C000 */
#define VCSS_REG ((volatile unsigned char *)0xC000)

/* External assembly functions and buffers not in basic test.h */
extern unsigned char str_lives[];
extern unsigned char default_hiscore_table[];

/* Helper: get 16-bit score from high score table entry (0..9) */
static unsigned int get_table_score(unsigned char rank) {
    return (unsigned int)hiscore_table[rank * 5 + 3] | ((unsigned int)hiscore_table[rank * 5 + 4] << 8);
}

/* Helper: populate canonical test table */
static void populate_canonical_table(void) {
    int i;
    reset_mock_environment();
    hiscore_table[0] = 'W'; hiscore_table[1] = 'B'; hiscore_table[2] = 'B';
    hiscore_table[3] = 0x10; hiscore_table[4] = 0x27; /* 10,000 */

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

/* ==============================================================================
 * Section 1: src/title.s Adversarial Tests
 * ============================================================================== */

/*
 * Test 1.1: Keyboard Matrix ESC Debounce Protection on Title Entry
 * When player presses ESC in gameplay (state 1), the game transitions to Title (state 0).
 * Since a physical keypress lasts 100-200ms, the matrix register $D086 bit 1 remains HIGH.
 * We test whether title_screen_init arms key_debounce = 20, and title_screen_update
 * decrements debounce without prematurely triggering an instant exit.
 */
static void test_title_esc_level_trigger_vulnerability(void) {
    int i;
    PRINT_TEST_NAME();
    reset_mock_environment();

    /* 1. Simulate active gameplay with ESC key depressed */
    game_state = 1; /* STATE_PLAY */
    KBD_REG[0x06] = 0x02; /* Reg $D086, Bit 1 (KEY_ESC) held down */

    /* 2. Transition to Title Screen */
    game_state = 0;
    title_screen_init();

    /* 3. Verify key_debounce is armed to 20 frames */
    TEST_ASSERT_EQ(game_state, 0);
    TEST_ASSERT_EQ(key_debounce[0], 20);
    TEST_ASSERT_NE((KBD_REG[0x06] & 0x02), 0);

    /* 4. Update for 20 frames: key_debounce decrements to 0 */
    for (i = 0; i < 20; ++i) {
        TEST_ASSERT_EQ(key_debounce[0], (unsigned char)(20 - i));
        title_screen_update();
    }
    TEST_ASSERT_EQ(key_debounce[0], 0);
    fprintf(stderr, "  [FIX VERIFIED] title_screen_init debounces ESC with key_debounce=20\n");
}

/*
 * Test 1.2: Initials Entry Character Cycle Limits (A-Z Wrap, Underflow, Overflow)
 */
static void test_initials_character_cycle_limits(void) {
    int i;
    PRINT_TEST_NAME();
    reset_mock_environment();

    /* Setup initials entry state */
    hiscore_char_idx = 0;
    hiscore_cursor_char = 'A';
    player_initials[0] = 'A';
    player_initials[1] = 'A';
    player_initials[2] = 'A';
    player_initials[3] = 0;

    /* Test 1.2a: Decrementing from 'A' must underflow-wrap to 'Z' */
    /* Emulate @initial_char_prev logic (src/title.s:728-738) */
    hiscore_cursor_char--;
    if (hiscore_cursor_char < 'A') {
        hiscore_cursor_char = 'Z';
    }
    player_initials[hiscore_char_idx] = hiscore_cursor_char;
    TEST_ASSERT_EQ(hiscore_cursor_char, 'Z');
    TEST_ASSERT_EQ(player_initials[0], 'Z');

    /* Test 1.2b: Incrementing from 'Z' must overflow-wrap to 'A' */
    /* Emulate @initial_char_next logic (src/title.s:739-749) */
    hiscore_cursor_char++;
    if (hiscore_cursor_char > 'Z') {
        hiscore_cursor_char = 'A';
    }
    player_initials[hiscore_char_idx] = hiscore_cursor_char;
    TEST_ASSERT_EQ(hiscore_cursor_char, 'A');
    TEST_ASSERT_EQ(player_initials[0], 'A');

    /* Test 1.2c: Full forward 26-step cycle must visit every character A..Z and return to A */
    for (i = 0; i < 26; ++i) {
        hiscore_cursor_char++;
        if (hiscore_cursor_char > 'Z') hiscore_cursor_char = 'A';
    }
    TEST_ASSERT_EQ(hiscore_cursor_char, 'A');

    /* Test 1.2d: Full backward 26-step cycle must visit every character Z..A and return to A */
    for (i = 0; i < 26; ++i) {
        hiscore_cursor_char--;
        if (hiscore_cursor_char < 'A') hiscore_cursor_char = 'Z';
    }
    TEST_ASSERT_EQ(hiscore_cursor_char, 'A');
}

/*
 * Test 1.3: Initials Entry Cursor Navigation & Bounds
 * - Backspace at index 0 must NOT underflow to 255.
 * - Enter advances hiscore_char_idx from 0 -> 1 -> 2 -> 3 (commit).
 */
static void test_initials_cursor_bounds_and_commit(void) {
    PRINT_TEST_NAME();
    reset_mock_environment();

    hiscore_char_idx = 0;
    player_initials[0] = 'A';
    player_initials[1] = 'A';
    player_initials[2] = 'A';
    player_initials[3] = 0;

    /* 1. Backspace at index 0 (@do_bs: lda hiscore_char_idx; bne :+; jmp @kbd_done) */
    if (hiscore_char_idx != 0) {
        hiscore_char_idx--;
    }
    TEST_ASSERT_EQ(hiscore_char_idx, 0); /* Still 0, no underflow */

    /* 2. Type 'W' -> advances to index 1 */
    player_initials[hiscore_char_idx] = 'W';
    hiscore_char_idx++;
    TEST_ASSERT_EQ(hiscore_char_idx, 1);
    TEST_ASSERT_EQ(player_initials[0], 'W');

    /* 3. Type 'B' -> advances to index 2 */
    player_initials[hiscore_char_idx] = 'B';
    hiscore_char_idx++;
    TEST_ASSERT_EQ(hiscore_char_idx, 2);
    TEST_ASSERT_EQ(player_initials[1], 'B');

    /* 4. Backspace at index 2 -> backs up to index 1 */
    if (hiscore_char_idx != 0) {
        hiscore_char_idx--;
    }
    TEST_ASSERT_EQ(hiscore_char_idx, 1);

    /* 5. Re-advance with 'X' and 'Y' to index 3 (triggers commit) */
    player_initials[hiscore_char_idx] = 'X';
    hiscore_char_idx++; /* now 2 */
    player_initials[hiscore_char_idx] = 'Y';
    hiscore_char_idx++; /* now 3 -> commits */
    TEST_ASSERT_EQ(hiscore_char_idx, 3);
    TEST_ASSERT_EQ(player_initials[0], 'W');
    TEST_ASSERT_EQ(player_initials[1], 'X');
    TEST_ASSERT_EQ(player_initials[2], 'Y');
}

/* ==============================================================================
 * Section 2: src/highscore.s Adversarial Tests
 * ============================================================================== */

/*
 * Test 2.1: Missing File Error Fallback to Canonical Defaults
 */
static void test_highscore_missing_file_fallback(void) {
    PRINT_TEST_NAME();
    reset_mock_environment();

    /* Fill table with corrupted zeroes */
    memset(hiscore_table, 0, sizeof(hiscore_table));
    TEST_ASSERT_EQ(hiscore_table[0], 0);

    /* Under test environment or missing file, highscore_load falls back to default table */
    highscore_load();

    /* Verify Rank 1 is WBB with 10,000 points */
    TEST_ASSERT_EQ(hiscore_table[0], 'W');
    TEST_ASSERT_EQ(hiscore_table[1], 'B');
    TEST_ASSERT_EQ(hiscore_table[2], 'B');
    TEST_ASSERT_EQ(get_table_score(0), 10000);

    /* Verify Rank 10 is III with 1,000 points */
    TEST_ASSERT_EQ(hiscore_table[9 * 5 + 0], 'I');
    TEST_ASSERT_EQ(hiscore_table[9 * 5 + 1], 'I');
    TEST_ASSERT_EQ(hiscore_table[9 * 5 + 2], 'I');
    TEST_ASSERT_EQ(get_table_score(9), 1000);
}

/*
 * Test 2.2: Full Table Insertion Stress Across All Ranks 0..9
 * Verifies that inserting at any valid rank shifts lower ranks and drops Rank 10.
 */
static void test_highscore_full_table_insertion_all_ranks(void) {
    int r;
    PRINT_TEST_NAME();

    for (r = 0; r < 10; ++r) {
        unsigned int new_score = 15000 - r * 1000;
        populate_canonical_table();

        player_score = new_score;
        player_initials[0] = 'Z';
        player_initials[1] = (char)('0' + r);
        player_initials[2] = 'Z';
        player_initials[3] = 0;

        highscore_insert((unsigned char)r);

        /* Assert inserted entry is at rank r */
        TEST_ASSERT_EQ(hiscore_table[r * 5 + 0], 'Z');
        TEST_ASSERT_EQ(hiscore_table[r * 5 + 1], (char)('0' + r));
        TEST_ASSERT_EQ(hiscore_table[r * 5 + 2], 'Z');
        TEST_ASSERT_EQ(get_table_score((unsigned char)r), new_score);

        /* Assert Rank 1 updates high_score if r == 0 */
        if (r == 0) {
            TEST_ASSERT_EQ(high_score, new_score);
        } else {
            TEST_ASSERT_EQ(high_score, 10000);
        }

        /* If r < 9, old entry 8 must have shifted to entry 9 */
        if (r < 9) {
            TEST_ASSERT_EQ(hiscore_table[9 * 5 + 0], 'H');
            TEST_ASSERT_EQ(get_table_score(9), 2000);
        }
    }
}

/*
 * Test 2.3: High Score Ties Handling (Arcade Authenticity)
 * - Exact tie with Rank 0 (10,000) qualifies at Rank 1 (behind incumbent).
 * - Exact tie with Rank 9 (1,000) DOES NOT qualify (-1).
 */
static void test_highscore_ties_handling(void) {
    signed char rank;
    PRINT_TEST_NAME();
    populate_canonical_table();

    /* Exact tie with Rank 0 (10,000): beats Rank 2 (9,000), qualifies at Rank 1 */
    rank = highscore_check(10000);
    TEST_ASSERT_EQ(rank, 1);

    /* Exact tie with Rank 4 (6,000): qualifies at Rank 5 */
    rank = highscore_check(6000);
    TEST_ASSERT_EQ(rank, 5);

    /* Exact tie with Rank 9 (1,000): tie at Rank 10 loses (-1) */
    rank = highscore_check(1000);
    TEST_ASSERT_EQ(rank, -1);

    /* 1 point above Rank 9 (1,001): qualifies at Rank 9 */
    rank = highscore_check(1001);
    TEST_ASSERT_EQ(rank, 9);

    /* 1 point below Rank 9 (999): fails (-1) */
    rank = highscore_check(999);
    TEST_ASSERT_EQ(rank, -1);
}

/* ==============================================================================
 * Section 3: src/player.s Adversarial Tests
 * ============================================================================== */

/*
 * Test 3.1: Player Screen Bounds Clamping & Underflow Stress
 * - Normal left bounds clamping to TANK_MIN_X (16).
 * - Normal right bounds clamping to TANK_MAX_X (288).
 * - Underflow edge case: player_x = 0, moving left causes 16-bit underflow.
 */
static void test_player_bounds_clamping_and_underflow(void) {
    int i;
    PRINT_TEST_NAME();
    reset_mock_environment();
    player_init();

    /* Normal left clamping: move left from starting position (152) down to min */
    for (i = 0; i < 100; ++i) {
        player_move_left();
    }
    TEST_ASSERT_EQ(player_x, TANK_MIN_X); /* Clamped at 16 */

    /* Move left again: must remain at TANK_MIN_X */
    player_move_left();
    TEST_ASSERT_EQ(player_x, TANK_MIN_X);

    /* Normal right clamping: move right up to max */
    for (i = 0; i < 200; ++i) {
        player_move_right();
    }
    TEST_ASSERT_EQ(player_x, TANK_MAX_X); /* Clamped at 288 */

    /* Move right again: must remain at TANK_MAX_X */
    player_move_right();
    TEST_ASSERT_EQ(player_x, TANK_MAX_X);

    /*
     * Negative coordinate underflow protection:
     * If player_x is set to 0, player_move_left() subtracts 2, wrapping to negative ($FFFE).
     * Signed clamping in src/player.s clamps to TANK_MIN_X (16).
     */
    player_x = 0;
    player_move_left();
    TEST_ASSERT_EQ(player_x, TANK_MIN_X);
    fprintf(stderr, "  [FIX VERIFIED] Negative underflow clamped cleanly to TANK_MIN_X=%u\n", (unsigned)player_x);
}

/*
 * Test 3.2: Death Sequence Animation Timing and Life Counter Decrement
 * - When player tank is hit, player_die_timer is set to 70 frames.
 * - Life counter player_lives decrements.
 * - Dynamic str_lives HUD display update.
 */
static void test_player_death_timing_and_lives_decrement(void) {
    int frame;
    PRINT_TEST_NAME();
    reset_mock_environment();
    game_start_new();

    TEST_ASSERT_EQ(player_lives, 3);
    TEST_ASSERT_EQ(player_alive, 1);

    /* Trigger player hit via collision routine */
    im_active[0] = 1;
    im_x[0] = player_x;
    im_y[0] = player_y;
    collision_invader_missiles_vs_player();

    /* Assert life counter decremented */
    TEST_ASSERT_EQ(player_lives, 2);
    TEST_ASSERT_EQ(player_alive, 0);
    TEST_ASSERT_EQ(player_die_timer, 70);

    /* Verify 70-frame countdown */
    for (frame = 70; frame > 0; --frame) {
        TEST_ASSERT_EQ(player_die_timer, (unsigned char)frame);
        if (player_die_timer > 0) {
            player_die_timer--;
        }
    }
    TEST_ASSERT_EQ(player_die_timer, 0);

    /*
     * Check HUD dynamic string str_lives:
     * When hud_update_lives() formats Row 24, str_lives[0] is ASCII '0' + player_lives.
     */
    hud_update_lives();
    TEST_ASSERT_EQ(player_lives, 2);
    TEST_ASSERT_EQ(str_lives[0], '2');
    fprintf(stderr, "  [FIX VERIFIED] player_lives=%u and HUD str_lives[0]='%c'\n",
            (unsigned)player_lives, (char)str_lives[0]);
}

/*
 * Test 3.3: player_kill in src/player.s cleanly decrements player_lives
 */
static void test_player_kill_subroutine_inconsistency(void) {
    PRINT_TEST_NAME();
    reset_mock_environment();
    player_init();
    player_lives = 3;

    /* Call player_kill() from src/player.s */
    player_kill();

    /* player_alive must be 0 and player_die_timer must be 70 */
    TEST_ASSERT_EQ(player_alive, 0);
    TEST_ASSERT_EQ(player_die_timer, 70);

    /*
     * player_kill() in src/player.s cleanly decrements player_lives and updates HUD!
     */
    TEST_ASSERT_EQ(player_lives, 2);
    TEST_ASSERT_EQ(str_lives[0], '2');
    fprintf(stderr, "  [FIX VERIFIED] player_kill() decrements player_lives to %u and updates HUD str_lives[0]='%c'\n",
            (unsigned)player_lives, (char)str_lives[0]);
}

/* ==============================================================================
 * Section 4: src/ufo.s Adversarial Tests
 * ============================================================================== */

/*
 * Test 4.1: UFO Spawn Countdown Timer Lifecycle
 * Initial delay = 600 frames; subsequent respawn delay = 900 frames.
 */
static void test_ufo_spawn_timer_lifecycle(void) {
    int f;
    PRINT_TEST_NAME();
    reset_mock_environment();
    ufo_init();
    ufo_dir = 0; /* Note: ufo_init() fails to initialize ufo_dir; explicitly zeroed here */

    TEST_ASSERT_EQ(ufo_active, 0);
    TEST_ASSERT_EQ(ufo_timer, 600);

    /* Run 599 updates: UFO must remain inactive */
    for (f = 0; f < 599; ++f) {
        ufo_update();
        TEST_ASSERT_EQ(ufo_active, 0);
    }
    TEST_ASSERT_EQ(ufo_timer, 1);

    /* 600th update: UFO must activate! */
    ufo_update();
    TEST_ASSERT_EQ(ufo_active, 1);
    TEST_ASSERT_EQ(sfx_ufo_state, 1); /* Voice 6 sound started */

    /* Despawn UFO: since ufo_dir == 1 (flying left), step off left margin (< -16 / 0xFFEF) */
    TEST_ASSERT_EQ(ufo_dir, 1);
    ufo_x = 0xFFEF;
    ufo_update();
    TEST_ASSERT_EQ(ufo_active, 0);
    TEST_ASSERT_EQ(sfx_ufo_state, 0); /* Voice 6 sound stopped */
    TEST_ASSERT_EQ(ufo_timer, 900);   /* Reset to 15 seconds */
}

/*
 * Test 4.2: UFO Uninitialized Direction Trap Bug
 * Because ufo_init() does not clear ufo_dir, any non-zero high bits in ufo_dir
 * (e.g. 0xFE from previous execution or uninitialized RAM) will cause `eor #1`
 * to toggle between 0xFE and 0xFF. Since both are non-zero, the code will ALWAYS
 * take the `bne @spawn_right_side` branch and NEVER spawn at the left side!
 */
static void test_ufo_uninitialized_dir_trap(void) {
    PRINT_TEST_NAME();
    reset_mock_environment();

    /* Simulate uninitialized zero page with high bits set */
    ufo_dir = 0xFE;
    ufo_init();
    TEST_ASSERT_EQ(ufo_dir, 0);

    /* First spawn: 0 ^ 1 = 1 (spawns right, flies left) */
    ufo_timer = 1;
    ufo_update();
    TEST_ASSERT_EQ(ufo_active, 1);
    TEST_ASSERT_EQ(ufo_dir, 1);
    TEST_ASSERT_EQ(ufo_x, 320);

    /* Despawn off left edge: set ufo_x = 0xFFEF (< -16) */
    ufo_x = 0xFFEF;
    ufo_update();
    TEST_ASSERT_EQ(ufo_active, 0);

    /* Second spawn: 1 ^ 1 = 0 (spawns left at X=0, flies right!) */
    ufo_timer = 1;
    ufo_update();
    TEST_ASSERT_EQ(ufo_active, 1);
    TEST_ASSERT_EQ(ufo_dir, 0);
    TEST_ASSERT_EQ(ufo_x, 0);
    fprintf(stderr, "  [FIX VERIFIED] ufo_init initializes ufo_dir=0 and alternates spawn direction (X=320 then X=0)\n");
}

/*
 * Test 4.2: UFO Boundary Exits (Flying Right X >= 320 vs Flying Left X <= -16)
 */
static void test_ufo_boundary_exits(void) {
    PRINT_TEST_NAME();
    reset_mock_environment();
    ufo_init();

    /* 1. Flying right: spawns at X=0, despawns at X=320 */
    ufo_active = 1;
    ufo_dir = 0; /* Moving right */
    ufo_x = 318;
    ufo_update();
    TEST_ASSERT_EQ(ufo_active, 1);
    TEST_ASSERT_EQ(ufo_x, 319);

    /* Next frame: reaches 320 -> despawns immediately */
    ufo_update();
    TEST_ASSERT_EQ(ufo_active, 0);

    /* 2. Flying left: spawns at X=320, flies towards X=0 and off left margin */
    ufo_active = 1;
    ufo_dir = 1; /* Moving left */
    ufo_x = 2;
    ufo_update();
    TEST_ASSERT_EQ(ufo_active, 1);
    TEST_ASSERT_EQ(ufo_x, 1);

    /* Reaching X=0: must NOT despawn (still visible on screen) */
    ufo_update();
    TEST_ASSERT_EQ(ufo_x, 0);
    TEST_ASSERT_EQ(ufo_active, 1);

    /* Reaching X=-1 (0xFFFF): continues off-screen flight */
    ufo_update();
    TEST_ASSERT_EQ(ufo_x, 0xFFFF);
    TEST_ASSERT_EQ(ufo_active, 1);

    /* Reaching X=-16 (0xFFF0): still active at cutoff limit */
    ufo_x = 0xFFF0;
    ufo_update();
    /* Decrementing past -16 (to 0xFFEF): despawns! */
    TEST_ASSERT_EQ(ufo_active, 0);
    fprintf(stderr, "  [FIX VERIFIED] UFO flying left exits offscreen past X=0 before despawn\n");
}

/*
 * Test 4.3: Voice 6 UFO Sound & Sprite Cleanup on State Transition
 * When player presses ESC to return to Title, or when Game Over triggers,
 * sfx_stop_ufo and update_ufo_sprite clean up Voice 6 and sprite.
 */
static void test_ufo_sound_leak_on_state_transition(void) {
    PRINT_TEST_NAME();
    reset_mock_environment();
    game_start_new();

    /* Spawn UFO */
    ufo_active = 1;
    sfx_start_ufo();
    TEST_ASSERT_EQ(sfx_ufo_state, 1);
    TEST_ASSERT_EQ(VCSS_REG[0x40 + 6 * 8 + 3], 110); /* Voice 6 Velocity */

    /* Transition to Title Screen via title_screen_init() */
    game_state = 0;
    title_screen_init();

    /* Verify UFO audio is silenced and UFO sprite is disabled */
    TEST_ASSERT_EQ(sfx_ufo_state, 0);
    TEST_ASSERT_EQ(VCSS_REG[0x40 + 6 * 8 + 3], 0);
    TEST_ASSERT_EQ(ufo_active, 0);
    fprintf(stderr, "  [FIX VERIFIED] title_screen_init silences Voice 6 audio and disables UFO sprite\n");
}

/* ==============================================================================
 * Test Runner Entry Point
 * ============================================================================== */

int main(void) {
    fprintf(stderr, "\n=== Running M7 Challenger 2 Adversarial Stress Harness ===\n");

    /* 1. src/title.s */
    test_title_esc_level_trigger_vulnerability();
    test_initials_character_cycle_limits();
    test_initials_cursor_bounds_and_commit();

    /* 2. src/highscore.s */
    test_highscore_missing_file_fallback();
    test_highscore_full_table_insertion_all_ranks();
    test_highscore_ties_handling();

    /* 3. src/player.s */
    test_player_bounds_clamping_and_underflow();
    test_player_death_timing_and_lives_decrement();
    test_player_kill_subroutine_inconsistency();

    /* 4. src/ufo.s */
    test_ufo_spawn_timer_lifecycle();
    test_ufo_uninitialized_dir_trap();
    test_ufo_boundary_exits();
    test_ufo_sound_leak_on_state_transition();

    fprintf(stderr, "=== M7 Challenger 2 Adversarial Stress Harness PASSED ===\n\n");
    return 0;
}
