/*
 * tests/sound_test.c - Subsystem 6: Sound Engine & VCSS SFX Subsystem
 * Tests:
 * - Sound engine initialization (unity volume, voices silenced)
 * - March tempo acceleration synchronized to living invaders
 * - 4-note descending bass march sequencer
 * - Laser pitch-sweep SFX triggering & duration timer
 * - Mystery UFO continuous warble start & stop
 * - Invader & player tank explosion triggers
 * - Synchronous 60 Hz sound_tick state updates
 */

#include "test.h"

static void setup_sound(void) {
    reset_mock_environment();
    sound_init();
    game_state = 1; /* Active gameplay */
    invaders_alive_cnt = 55;
    sound_march_idx = 0;
    sound_march_timer = 55;
    sound_march_tempo = 55;
    sfx_laser_timer = 0;
    sfx_explosion_timer = 0;
    sfx_ufo_state = 0;
}

static void test_sound_init(void) {
    volatile unsigned char *vcss = (volatile unsigned char *)0xC000;
    int i;
    PRINT_TEST_NAME();

    setup_sound();

    /* Master stereo volume should be set to 128 (unity) */
    TEST_ASSERT_EQ(vcss[0x00], 128); /* VCSS_MASTER_LEFT */
    TEST_ASSERT_EQ(vcss[0x01], 128); /* VCSS_MASTER_RIGHT */

    /* All 8 voices should have velocity = 0 */
    for (i = 0; i < 8; ++i) {
        TEST_ASSERT_EQ(vcss[0x40 + (i * 8) + 3], 0); /* V_VELOCITY */
    }
}

static void test_march_tempo_formula(void) {
    PRINT_TEST_NAME();

    setup_sound();
    game_state = 1; /* Active gameplay */

    /* 55 alive -> tempo 55 */
    invaders_alive_cnt = 55;
    sound_march_timer = 0;
    sound_tick();
    TEST_ASSERT_EQ(sound_march_tempo, 55);
    TEST_ASSERT_EQ(sound_march_timer, 55);

    /* 20 alive -> tempo 20 */
    invaders_alive_cnt = 20;
    sound_march_timer = 0;
    sound_tick();
    TEST_ASSERT_EQ(sound_march_tempo, 20);
    TEST_ASSERT_EQ(sound_march_timer, 20);

    /* 4 alive -> tempo 4 (max acceleration floor) */
    invaders_alive_cnt = 4;
    sound_march_timer = 0;
    sound_tick();
    TEST_ASSERT_EQ(sound_march_tempo, 4);
    TEST_ASSERT_EQ(sound_march_timer, 4);

    /* 1 alive -> tempo 4 */
    invaders_alive_cnt = 1;
    sound_march_timer = 0;
    sound_tick();
    TEST_ASSERT_EQ(sound_march_tempo, 4);
    TEST_ASSERT_EQ(sound_march_timer, 4);
}

static void test_march_4_note_sequence(void) {
    PRINT_TEST_NAME();

    setup_sound();

    /* March note index cycles 0 -> 1 -> 2 -> 3 -> 0 */
    sound_march_idx = 0;
    sfx_play_march();
    TEST_ASSERT_EQ(sound_march_idx, 1);

    sfx_play_march();
    TEST_ASSERT_EQ(sound_march_idx, 2);

    sfx_play_march();
    TEST_ASSERT_EQ(sound_march_idx, 3);

    sfx_play_march();
    TEST_ASSERT_EQ(sound_march_idx, 0);
}

static void test_laser_sfx_trigger(void) {
    PRINT_TEST_NAME();

    setup_sound();

    sfx_play_laser();

    /* Laser timer should be loaded with non-zero duration */
    TEST_ASSERT_GT(sfx_laser_timer, 0);
}

static void test_ufo_warble_start_stop(void) {
    PRINT_TEST_NAME();

    setup_sound();

    sfx_start_ufo();
    TEST_ASSERT_EQ(sfx_ufo_state, 1);

    sfx_stop_ufo();
    TEST_ASSERT_EQ(sfx_ufo_state, 0);
}

static void test_sound_tick_timer_decrement(void) {
    unsigned char initial_laser;
    unsigned char initial_march;
    PRINT_TEST_NAME();

    setup_sound();

    sfx_play_laser();
    initial_laser = sfx_laser_timer;
    initial_march = sound_march_timer;

    sound_tick();

    /* Active timers should decrement on 60 Hz frame tick */
    if (initial_laser > 0) {
        TEST_ASSERT_LT(sfx_laser_timer, initial_laser);
    }
    if (initial_march > 0) {
        TEST_ASSERT_LT(sound_march_timer, initial_march);
    }
}

static void test_invader_explosion_sfx(void) {
    volatile unsigned char *vcss = (volatile unsigned char *)0xC000;
    volatile unsigned char *timbre3 = vcss + 0x80 + (3 * 32);
    volatile unsigned char *voice7 = vcss + 0x40 + (7 * 8);
    int i;
    PRINT_TEST_NAME();

    setup_sound();

    /* Verify Timbre 3 (SFX_EXPLOSION) parameters */
    TEST_ASSERT_EQ(timbre3[0], 0x20);  /* Osc 1: saw (2 << 4) */
    TEST_ASSERT_EQ(timbre3[1], 240);   /* Osc 1 Attack */
    TEST_ASSERT_EQ(timbre3[2], 128);   /* Osc 1 Decay */
    TEST_ASSERT_EQ(timbre3[3], 192);   /* Osc 1 Sustain: 64 | auto-release (0x80) */
    TEST_ASSERT_EQ(timbre3[4], 54);    /* Osc 1 Release */
    TEST_ASSERT_EQ(timbre3[5], 0);     /* Osc 1 Level */
    TEST_ASSERT_EQ(timbre3[6], 0);     /* Osc 2 Detune Lo */
    TEST_ASSERT_EQ(timbre3[7], 0);     /* Osc 2 Detune Hi */
    TEST_ASSERT_EQ(timbre3[8], 0);     /* Osc 2 Ctrl */
    TEST_ASSERT_EQ(timbre3[9], 255);   /* Osc 2 Attack */
    TEST_ASSERT_EQ(timbre3[10], 128);  /* Osc 2 Decay */
    TEST_ASSERT_EQ(timbre3[11], 64);   /* Osc 2 Sustain */
    TEST_ASSERT_EQ(timbre3[12], 128);  /* Osc 2 Release */
    TEST_ASSERT_EQ(timbre3[13], 0);    /* Osc 2 Level */
    TEST_ASSERT_EQ(timbre3[14], 0);    /* FM Depth */
    TEST_ASSERT_EQ(timbre3[15], 0);    /* Feedback Depth */
    TEST_ASSERT_EQ(timbre3[16], 40);   /* Noise Level */
    TEST_ASSERT_EQ(timbre3[17], 64);   /* Ring Level */
    TEST_ASSERT_EQ(timbre3[18], 0x1C); /* Options: Osc 2 octave +1 (0x10) | Ring<-Noise (0x08) | Noise<-Osc 2 (0x04) */
    for (i = 19; i < 32; ++i) {
        TEST_ASSERT_EQ(timbre3[i], 0);
    }

    /* Trigger invader explosion and verify Voice 7 plays C4 (1429 = 0x0595) at L/R 127 */
    sfx_play_invader_explosion();
    TEST_ASSERT_EQ(voice7[0], 0x95); /* V_PITCH_LO (<1429) */
    TEST_ASSERT_EQ(voice7[1], 0x05); /* V_PITCH_HI (>1429) */
    TEST_ASSERT_EQ(voice7[3], 127);  /* V_VELOCITY */
    TEST_ASSERT_EQ(voice7[4], 127);  /* V_LEFT_LVL */
    TEST_ASSERT_EQ(voice7[5], 127);  /* V_RIGHT_LVL */
}

int main(void) {
    fprintf(stderr, "=== Running Subsystem 6: Sound Tests ===\n");

    test_sound_init();
    test_march_tempo_formula();
    test_march_4_note_sequence();
    test_laser_sfx_trigger();
    test_ufo_warble_start_stop();
    test_sound_tick_timer_decrement();
    test_invader_explosion_sfx();

    fprintf(stderr, "=== Subsystem 6: Sound Tests Complete ===\n");
    return 0;
}
