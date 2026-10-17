/*
 * tests/highscore_test.c - Subsystem 5: High Score Table Persistence & Entry
 * Tests:
 * - Default table initialization (WBB #1 with 10,000 pts)
 * - 50-byte fixed-width format (10 entries x 5 bytes)
 * - Qualification check for scores qualifying for top-10
 * - In-place insertion and downward shifting of lower ranks
 * - Top-10 truncation (11th score dropped)
 */

#include "test.h"

void game_start_playing(void);

static void seed_canonical_table(void) {
    int i;
    reset_mock_environment();

    /* 10 entries x 5 bytes = 50 bytes */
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

static unsigned int get_score_at_rank(unsigned char rank) {
    return hiscore_table[rank * 5 + 3] | (hiscore_table[rank * 5 + 4] << 8);
}

static void test_default_hiscore_table(void) {
    unsigned int score_0;
    unsigned int score_1;
    unsigned int score_9;
    PRINT_TEST_NAME();

    reset_mock_environment();
    highscore_init();

    score_0 = get_score_at_rank(0);
    score_1 = get_score_at_rank(1);
    score_9 = get_score_at_rank(9);

    /* Rank 1 must be WBB with 10,000 points */
    TEST_ASSERT_EQ(hiscore_table[0], 'W');
    TEST_ASSERT_EQ(hiscore_table[1], 'B');
    TEST_ASSERT_EQ(hiscore_table[2], 'B');
    TEST_ASSERT_EQ(score_0, 10000);

    /* Rank 2 must be AAA with 9,000 points */
    TEST_ASSERT_EQ(score_1, 9000);

    /* Rank 10 must be III with 1,000 points */
    TEST_ASSERT_EQ(score_9, 1000);
}

static void test_highscore_qualification(void) {
    signed char rank;
    PRINT_TEST_NAME();

    seed_canonical_table();

    /* Score 12,000 beats Rank 1 (10,000) -> qualifies at rank 0 */
    rank = highscore_check(12000);
    TEST_ASSERT_EQ(rank, 0);

    /* Score 9,500 falls between Rank 1 (10,000) and Rank 2 (9,000) -> qualifies at rank 1 */
    rank = highscore_check(9500);
    TEST_ASSERT_EQ(rank, 1);

    /* Score 1,500 qualifies at rank 9 */
    rank = highscore_check(1500);
    TEST_ASSERT_EQ(rank, 9);

    /* Score 1,000 ties Rank 10 -> does not qualify (-1) */
    rank = highscore_check(1000);
    TEST_ASSERT_EQ(rank, -1);

    /* Score 500 -> does not qualify (-1) */
    rank = highscore_check(500);
    TEST_ASSERT_EQ(rank, -1);
}

static void test_highscore_insertion_and_shift(void) {
    PRINT_TEST_NAME();

    seed_canonical_table();

    /* Set up insertion inputs */
    player_score = 9500;
    hiscore_cursor_char = 'N';

    /* Call genuine assembly entry point via c_wrappers.s */
    highscore_insert(1);

    /* Assert array shifted by assembly routine */
    TEST_ASSERT_EQ(hiscore_table[0], 'W');
    TEST_ASSERT_EQ(get_score_at_rank(0), 10000);

    TEST_ASSERT_EQ(hiscore_table[1 * 5 + 0], 'N');
    TEST_ASSERT_EQ(hiscore_table[1 * 5 + 1], 'E');
    TEST_ASSERT_EQ(hiscore_table[1 * 5 + 2], 'W');
    TEST_ASSERT_EQ(get_score_at_rank(1), 9500);

    /* Rank 2 shifted from old Rank 1 */
    TEST_ASSERT_EQ(hiscore_table[2 * 5 + 0], 'A');
    TEST_ASSERT_EQ(get_score_at_rank(2), 9000);

    /* Rank 9 shifted from old Rank 8 */
    TEST_ASSERT_EQ(hiscore_table[9 * 5 + 0], 'H');
    TEST_ASSERT_EQ(get_score_at_rank(9), 2000);
}

extern char player_initials[4];

static void test_highscore_insert_rank_0(void) {
    PRINT_TEST_NAME();

    seed_canonical_table();

    player_score = 15000;
    player_initials[0] = 'T';
    player_initials[1] = 'O';
    player_initials[2] = 'P';
    player_initials[3] = 0;

    highscore_insert(0);

    /* Rank 1 is now TOP with 15,000 points */
    TEST_ASSERT_EQ(hiscore_table[0], 'T');
    TEST_ASSERT_EQ(hiscore_table[1], 'O');
    TEST_ASSERT_EQ(hiscore_table[2], 'P');
    TEST_ASSERT_EQ(get_score_at_rank(0), 15000);
    TEST_ASSERT_EQ(high_score, 15000);

    /* Old Rank 1 shifted to Rank 2 */
    TEST_ASSERT_EQ(hiscore_table[1 * 5 + 0], 'W');
    TEST_ASSERT_EQ(get_score_at_rank(1), 10000);

    /* Old Rank 9 shifted to Rank 10 */
    TEST_ASSERT_EQ(hiscore_table[9 * 5 + 0], 'H');
    TEST_ASSERT_EQ(get_score_at_rank(9), 2000);
}

static void test_highscore_insert_rank_9(void) {
    PRINT_TEST_NAME();

    seed_canonical_table();

    player_score = 1200;
    player_initials[0] = 'E';
    player_initials[1] = 'N';
    player_initials[2] = 'D';
    player_initials[3] = 0;

    highscore_insert(9);

    /* Rank 9 remains untouched */
    TEST_ASSERT_EQ(hiscore_table[8 * 5 + 0], 'H');
    TEST_ASSERT_EQ(get_score_at_rank(8), 2000);

    /* Rank 10 is replaced by END with 1,200 points */
    TEST_ASSERT_EQ(hiscore_table[9 * 5 + 0], 'E');
    TEST_ASSERT_EQ(hiscore_table[9 * 5 + 1], 'N');
    TEST_ASSERT_EQ(hiscore_table[9 * 5 + 2], 'D');
    TEST_ASSERT_EQ(get_score_at_rank(9), 1200);
}

static void test_highscore_load_fallback(void) {
    PRINT_TEST_NAME();

    reset_mock_environment();
    memset(hiscore_table, 0, sizeof(hiscore_table));

    highscore_load();

    /* Under __TEST__ or file error, highscore_load falls back to default table */
    TEST_ASSERT_EQ(hiscore_table[0], 'W');
    TEST_ASSERT_EQ(get_score_at_rank(0), 10000);
    TEST_ASSERT_EQ(get_score_at_rank(9), 1000);
}

static void test_state_machine_transitions(void) {
    signed char q_rank;
    PRINT_TEST_NAME();

    reset_mock_environment();
    highscore_init();

    /* 1. New game session initializes to Title Screen (state 0) */
    game_start_new();
    TEST_ASSERT_EQ(game_state, 0);

    /* 2. Space starts active gameplay (state 1) */
    game_start_playing();
    TEST_ASSERT_EQ(game_state, 1);
    TEST_ASSERT_EQ(player_lives, INITIAL_LIVES);

    /* 3. High score check on high score qualifies */
    q_rank = highscore_check(11000);
    TEST_ASSERT_EQ(q_rank, 0);

    /* 4. Non-qualifying score does not qualify */
    q_rank = highscore_check(500);
    TEST_ASSERT_EQ(q_rank, -1);
}

static void test_highscore_ties_and_bounds_stress(void) {
    signed char rank;
    unsigned int rank_scores[10];
    int r;
    PRINT_TEST_NAME();

    seed_canonical_table();

    /* Extract canonical scores: 10000, 9000, ..., 1000 */
    for (r = 0; r < 10; ++r) {
        rank_scores[r] = get_score_at_rank((unsigned char)r);
    }

    /* Test exact tie against each rank */
    /* Tie with rank 0 (10,000) beats rank 1 (9,000) -> qualifies at rank 1 */
    rank = highscore_check(rank_scores[0]);
    TEST_ASSERT_EQ(rank, 1);

    /* Tie with rank 1 (9,000) beats rank 2 (8,000) -> qualifies at rank 2 */
    rank = highscore_check(rank_scores[1]);
    TEST_ASSERT_EQ(rank, 2);

    /* Tie with rank 2 (8,000) -> qualifies at rank 3 */
    rank = highscore_check(rank_scores[2]);
    TEST_ASSERT_EQ(rank, 3);

    /* Tie with rank 3 (7,000) -> qualifies at rank 4 */
    rank = highscore_check(rank_scores[3]);
    TEST_ASSERT_EQ(rank, 4);

    /* Tie with rank 4 (6,000) -> qualifies at rank 5 */
    rank = highscore_check(rank_scores[4]);
    TEST_ASSERT_EQ(rank, 5);

    /* Tie with rank 5 (5,000) -> qualifies at rank 6 */
    rank = highscore_check(rank_scores[5]);
    TEST_ASSERT_EQ(rank, 6);

    /* Tie with rank 6 (4,000) -> qualifies at rank 7 */
    rank = highscore_check(rank_scores[6]);
    TEST_ASSERT_EQ(rank, 7);

    /* Tie with rank 7 (3,000) -> qualifies at rank 8 */
    rank = highscore_check(rank_scores[7]);
    TEST_ASSERT_EQ(rank, 8);

    /* Tie with rank 8 (2,000) -> qualifies at rank 9 */
    rank = highscore_check(rank_scores[8]);
    TEST_ASSERT_EQ(rank, 9);

    /* Tie with rank 9 (1,000) -> does not qualify (-1) */
    rank = highscore_check(rank_scores[9]);
    TEST_ASSERT_EQ(rank, -1);

    /* Edge-case scores */
    /* 0 (minimum score) -> does not qualify */
    rank = highscore_check(0);
    TEST_ASSERT_EQ(rank, -1);

    /* 999 (one point below rank 9) -> does not qualify */
    rank = highscore_check(999);
    TEST_ASSERT_EQ(rank, -1);

    /* 1000 (equal to rank 9) -> does not qualify */
    rank = highscore_check(1000);
    TEST_ASSERT_EQ(rank, -1);

    /* 1001 (one point above rank 9) -> qualifies at rank 9 */
    rank = highscore_check(1001);
    TEST_ASSERT_EQ(rank, 9);

    /* 9999 (one point below rank 0) -> qualifies at rank 1 */
    rank = highscore_check(9999);
    TEST_ASSERT_EQ(rank, 1);

    /* 10001 (one point above rank 0) -> qualifies at rank 0 */
    rank = highscore_check(10001);
    TEST_ASSERT_EQ(rank, 0);

    /* 65535 (maximum 16-bit unsigned score) -> qualifies at rank 0 */
    rank = highscore_check(65535U);
    TEST_ASSERT_EQ(rank, 0);
}

static void test_highscore_consecutive_inserts_and_truncation(void) {
    int i;
    PRINT_TEST_NAME();

    seed_canonical_table();

    /* 1. Insert at middle rank 4 (score 6500) */
    player_score = 6500;
    player_initials[0] = 'M';
    player_initials[1] = 'I';
    player_initials[2] = 'D';
    player_initials[3] = 0;
    highscore_insert(4);

    /* Ranks 0..3 untouched: WBB(10000), AAA(9000), BBB(8000), CCC(7000) */
    TEST_ASSERT_EQ(hiscore_table[0], 'W');
    TEST_ASSERT_EQ(get_score_at_rank(0), 10000);
    TEST_ASSERT_EQ(hiscore_table[1 * 5 + 0], 'A');
    TEST_ASSERT_EQ(get_score_at_rank(1), 9000);
    TEST_ASSERT_EQ(hiscore_table[2 * 5 + 0], 'B');
    TEST_ASSERT_EQ(get_score_at_rank(2), 8000);
    TEST_ASSERT_EQ(hiscore_table[3 * 5 + 0], 'C');
    TEST_ASSERT_EQ(get_score_at_rank(3), 7000);

    /* Rank 4 is now MID 6500 */
    TEST_ASSERT_EQ(hiscore_table[4 * 5 + 0], 'M');
    TEST_ASSERT_EQ(hiscore_table[4 * 5 + 1], 'I');
    TEST_ASSERT_EQ(hiscore_table[4 * 5 + 2], 'D');
    TEST_ASSERT_EQ(get_score_at_rank(4), 6500);

    /* Rank 5 is shifted old Rank 4: DDD 6000 */
    TEST_ASSERT_EQ(hiscore_table[5 * 5 + 0], 'D');
    TEST_ASSERT_EQ(get_score_at_rank(5), 6000);

    /* Rank 9 is shifted old Rank 8: HHH 2000; III 1000 truncated */
    TEST_ASSERT_EQ(hiscore_table[9 * 5 + 0], 'H');
    TEST_ASSERT_EQ(get_score_at_rank(9), 2000);

    /* 2. Multiple sequential insertions replacing the entire table */
    for (i = 0; i < 10; ++i) {
        unsigned int sc = 50000U + (unsigned int)(10 - i) * 1000U;
        player_score = sc;
        player_initials[0] = 'X';
        player_initials[1] = (char)('0' + i);
        player_initials[2] = 'Y';
        player_initials[3] = 0;
        highscore_insert((unsigned char)i);
    }

    /* Verify all 10 entries were replaced and sorted properly */
    for (i = 0; i < 10; ++i) {
        unsigned int expected_sc = 50000U + (unsigned int)(10 - i) * 1000U;
        TEST_ASSERT_EQ(hiscore_table[i * 5 + 0], 'X');
        TEST_ASSERT_EQ(hiscore_table[i * 5 + 1], '0' + i);
        TEST_ASSERT_EQ(hiscore_table[i * 5 + 2], 'Y');
        TEST_ASSERT_EQ(get_score_at_rank((unsigned char)i), expected_sc);
    }
    /* Session high_score must match new Rank 0 */
    TEST_ASSERT_EQ(high_score, 60000U);
}

static void test_highscore_initials_sanitization_and_bounds(void) {
    PRINT_TEST_NAME();

    seed_canonical_table();

    /* Non-alphabetic initial (e.g. space, symbol, number) defaults to "NEW" */
    player_score = 9900;
    player_initials[0] = ' ';
    player_initials[1] = 'A';
    player_initials[2] = 'B';
    player_initials[3] = 0;
    highscore_insert(1);

    TEST_ASSERT_EQ(hiscore_table[1 * 5 + 0], 'N');
    TEST_ASSERT_EQ(hiscore_table[1 * 5 + 1], 'E');
    TEST_ASSERT_EQ(hiscore_table[1 * 5 + 2], 'W');
    TEST_ASSERT_EQ(get_score_at_rank(1), 9900);

    /* Initial with number defaults to "NEW" */
    player_score = 9800;
    player_initials[0] = '1';
    player_initials[1] = '2';
    player_initials[2] = '3';
    player_initials[3] = 0;
    highscore_insert(2);

    TEST_ASSERT_EQ(hiscore_table[2 * 5 + 0], 'N');
    TEST_ASSERT_EQ(hiscore_table[2 * 5 + 1], 'E');
    TEST_ASSERT_EQ(hiscore_table[2 * 5 + 2], 'W');
    TEST_ASSERT_EQ(get_score_at_rank(2), 9800);

    /* Valid alphabetic initials are preserved */
    player_score = 9700;
    player_initials[0] = 'V';
    player_initials[1] = 'C';
    player_initials[2] = 'S';
    player_initials[3] = 0;
    highscore_insert(3);

    TEST_ASSERT_EQ(hiscore_table[3 * 5 + 0], 'V');
    TEST_ASSERT_EQ(hiscore_table[3 * 5 + 1], 'C');
    TEST_ASSERT_EQ(hiscore_table[3 * 5 + 2], 'S');
    TEST_ASSERT_EQ(get_score_at_rank(3), 9700);

    /* Out of bounds rank >= 10 must NOT modify the table */
    player_score = 65000U;
    player_initials[0] = 'B';
    player_initials[1] = 'A';
    player_initials[2] = 'D';
    highscore_insert(10);
    highscore_insert(255);

    /* Rank 0 must still be WBB 10,000, not BAD 65000 */
    TEST_ASSERT_EQ(hiscore_table[0], 'W');
    TEST_ASSERT_EQ(get_score_at_rank(0), 10000);
}

int main(void) {
    fprintf(stderr, "=== Running Subsystem 5: High Score Tests ===\n");

    test_default_hiscore_table();
    test_highscore_qualification();
    test_highscore_insertion_and_shift();
    test_highscore_insert_rank_0();
    test_highscore_insert_rank_9();
    test_highscore_load_fallback();
    test_state_machine_transitions();
    test_highscore_ties_and_bounds_stress();
    test_highscore_consecutive_inserts_and_truncation();
    test_highscore_initials_sanitization_and_bounds();

    fprintf(stderr, "=== Subsystem 5: High Score Tests Complete ===\n");
    return 0;
}
