/*
 * adversarial_sound_test.c - Adversarial stress test for VCSS Sound Engine
 * Run under sim65 in m3_reviewer_1
 */

#include "test.h"

static volatile unsigned char *vcss = (volatile unsigned char *)0xC000;

static void reset_test_state(void) {
    reset_mock_environment();
    sound_init();
    game_state = 1; /* Play mode */
    invaders_alive_cnt = 55;
    sound_march_idx = 0;
    sound_march_timer = 55;
    sound_march_tempo = 55;
    sfx_laser_timer = 0;
    sfx_explosion_timer = 0;
    sfx_ufo_state = 0;
}

/* Stress Test 1: Full 4-Note March Pitch & Modulo Verification */
static void test_march_pitches_and_cycle(void) {
    int i;
    unsigned int pitches[4];
    PRINT_TEST_NAME();

    reset_test_state();

    /* March pitches expected: 318, 300, 283, 267 */
    for (i = 0; i < 8; ++i) {
        unsigned int expected = (i % 4 == 0) ? 318 :
                                (i % 4 == 1) ? 300 :
                                (i % 4 == 2) ? 283 : 267;
        sfx_play_march();
        pitches[i % 4] = vcss[0x40 + (4 * 8) + 0] | (vcss[0x40 + (4 * 8) + 1] << 8);
        TEST_ASSERT_EQ(pitches[i % 4], expected);
        TEST_ASSERT_EQ(vcss[0x40 + (4 * 8) + 3], 120); /* Velocity 120 */
        TEST_ASSERT_EQ(sound_march_idx, (i + 1) % 4);
    }
}

/* Stress Test 2: March Tempo Acceleration Boundary Values */
static void test_march_acceleration_bounds(void) {
    PRINT_TEST_NAME();

    reset_test_state();

    /* Test 55 invaders down to 0 */
    invaders_alive_cnt = 55;
    sound_march_timer = 1;
    sound_tick();
    TEST_ASSERT_EQ(sound_march_tempo, 55);
    TEST_ASSERT_EQ(sound_march_timer, 55);

    /* 5 invaders alive */
    invaders_alive_cnt = 5;
    sound_march_timer = 1;
    sound_tick();
    TEST_ASSERT_EQ(sound_march_tempo, 5);
    TEST_ASSERT_EQ(sound_march_timer, 5);

    /* 4 invaders alive (floor threshold) */
    invaders_alive_cnt = 4;
    sound_march_timer = 1;
    sound_tick();
    TEST_ASSERT_EQ(sound_march_tempo, 4);
    TEST_ASSERT_EQ(sound_march_timer, 4);

    /* 3 invaders alive (clamped to 4) */
    invaders_alive_cnt = 3;
    sound_march_timer = 1;
    sound_tick();
    TEST_ASSERT_EQ(sound_march_tempo, 4);
    TEST_ASSERT_EQ(sound_march_timer, 4);

    /* 1 invader alive (clamped to 4) */
    invaders_alive_cnt = 1;
    sound_march_timer = 1;
    sound_tick();
    TEST_ASSERT_EQ(sound_march_tempo, 4);
    TEST_ASSERT_EQ(sound_march_timer, 4);

    /* 0 invaders alive (wave cleared - march must NOT trigger) */
    invaders_alive_cnt = 0;
    sound_march_timer = 1;
    sound_tick();
    /* sound_march_timer should remain 1 because it's skipped */
    TEST_ASSERT_EQ(sound_march_timer, 1);
}

/* Stress Test 3: Laser Lifecycle & Voice Isolation */
static void test_laser_lifecycle_and_isolation(void) {
    int frame;
    PRINT_TEST_NAME();

    reset_test_state();

    sfx_play_laser();
    TEST_ASSERT_EQ(sfx_laser_timer, 10);
    TEST_ASSERT_EQ(vcss[0x40 + (5 * 8) + 3], 127); /* Laser velocity 127 */
    TEST_ASSERT_EQ(vcss[0x40 + (5 * 8) + 0], 1604 & 0xFF); /* D4 low */
    TEST_ASSERT_EQ(vcss[0x40 + (5 * 8) + 1], 1604 >> 8);   /* D4 high */

    /* Ensure other voices not touched */
    TEST_ASSERT_EQ(vcss[0x40 + (4 * 8) + 3], 0); /* Voice 4 silent */
    TEST_ASSERT_EQ(vcss[0x40 + (6 * 8) + 3], 0); /* Voice 6 silent */
    TEST_ASSERT_EQ(vcss[0x40 + (7 * 8) + 3], 0); /* Voice 7 silent */

    /* Run 9 ticks: velocity should remain 127 */
    for (frame = 1; frame <= 9; ++frame) {
        sound_tick();
        TEST_ASSERT_EQ(sfx_laser_timer, 10 - frame);
        TEST_ASSERT_EQ(vcss[0x40 + (5 * 8) + 3], 127);
    }

    /* 10th tick: laser timer hits 0, voice 5 muted */
    sound_tick();
    TEST_ASSERT_EQ(sfx_laser_timer, 0);
    TEST_ASSERT_EQ(vcss[0x40 + (5 * 8) + 3], 0);
}

/* Stress Test 4: Explosion Priority & Dynamic Cutoff Sweep */
static void test_explosion_priority_and_sweep(void) {
    int f;
    PRINT_TEST_NAME();

    reset_test_state();

    /* Trigger Tank Explosion (70 frames) */
    sfx_play_tank_explosion();
    TEST_ASSERT_EQ(sfx_explosion_timer, 70);
    TEST_ASSERT_EQ(vcss[0x80 + (3 * 32) + 20], 160); /* Initial Cutoff 160 */
    TEST_ASSERT_EQ(vcss[0x40 + (7 * 8) + 3], 127);

    /* Try to interrupt with Invader Explosion while timer > 8 */
    sfx_play_invader_explosion();
    /* Must be ignored: timer still 70, cutoff still 160 */
    TEST_ASSERT_EQ(sfx_explosion_timer, 70);
    TEST_ASSERT_EQ(vcss[0x80 + (3 * 32) + 20], 160);

    /* Step 20 frames, verify cutoff decreases */
    for (f = 0; f < 20; ++f) {
        sound_tick();
    }
    TEST_ASSERT_EQ(sfx_explosion_timer, 50);
    /* Cutoff should have decreased from 160 by 20 * 2 = 40 -> 120 */
    TEST_ASSERT_EQ(vcss[0x80 + (3 * 32) + 20], 120);

    /* Step remaining frames until explosion finishes */
    for (f = 0; f < 50; ++f) {
        sound_tick();
    }
    TEST_ASSERT_EQ(sfx_explosion_timer, 0);
    TEST_ASSERT_EQ(vcss[0x40 + (7 * 8) + 3], 0); /* Silenced */
    TEST_ASSERT_EQ(vcss[0x80 + (3 * 32) + 20], 130); /* Reset to default 130 */

    /* Now Invader explosion CAN be triggered */
    sfx_play_invader_explosion();
    TEST_ASSERT_EQ(sfx_explosion_timer, 8);
    TEST_ASSERT_EQ(vcss[0x80 + (3 * 32) + 20], 130);
    TEST_ASSERT_EQ(vcss[0x40 + (7 * 8) + 3], 127);

    /* Invader explosion expires after 8 frames */
    for (f = 0; f < 8; ++f) {
        sound_tick();
    }
    TEST_ASSERT_EQ(sfx_explosion_timer, 0);
    TEST_ASSERT_EQ(vcss[0x40 + (7 * 8) + 3], 0);
}

/* Stress Test 5: UFO Continuous Warble & Coexistence with Laser */
static void test_ufo_warble_and_laser_coexistence(void) {
    PRINT_TEST_NAME();

    reset_test_state();

    /* Start UFO warble */
    sfx_start_ufo();
    TEST_ASSERT_EQ(sfx_ufo_state, 1);
    TEST_ASSERT_EQ(vcss[0x40 + (6 * 8) + 3], 110); /* Velocity 110 */
    TEST_ASSERT_EQ(vcss[0x40 + (6 * 8) + 0], 2403 & 0xFF); /* A4 carrier low */
    TEST_ASSERT_EQ(vcss[0x40 + (6 * 8) + 1], 2403 >> 8);   /* A4 carrier high */

    /* While UFO is active, fire laser */
    sfx_play_laser();
    TEST_ASSERT_EQ(sfx_laser_timer, 10);
    TEST_ASSERT_EQ(vcss[0x40 + (5 * 8) + 3], 127);

    /* UFO voice 6 should still be playing */
    TEST_ASSERT_EQ(vcss[0x40 + (6 * 8) + 3], 110);

    /* Run 15 ticks (laser expires, UFO remains) */
    {
        int f;
        for (f = 0; f < 15; ++f) {
            sound_tick();
        }
    }
    TEST_ASSERT_EQ(sfx_laser_timer, 0);
    TEST_ASSERT_EQ(vcss[0x40 + (5 * 8) + 3], 0);  /* Laser muted */
    TEST_ASSERT_EQ(vcss[0x40 + (6 * 8) + 3], 110); /* UFO still going */

    /* Stop UFO */
    sfx_stop_ufo();
    TEST_ASSERT_EQ(sfx_ufo_state, 0);
    TEST_ASSERT_EQ(vcss[0x40 + (6 * 8) + 3], 0);  /* UFO muted */
}

/* Stress Test 6: Theme Music Sequencer Progress & Looping */
static void test_theme_music_sequencer(void) {
    int f;
    unsigned char notes_heard = 0;
    PRINT_TEST_NAME();

    reset_test_state();

    /* Step through 300 frames (~5 seconds of music) */
    for (f = 0; f < 300; ++f) {
        sound_tick();
        /* Check if Voice 0 (Bass) or Voice 1 (Arp) or Voice 2 (Pad) triggered */
        if (vcss[0x40 + (0 * 8) + 3] > 0 ||
            vcss[0x40 + (1 * 8) + 3] > 0 ||
            vcss[0x40 + (2 * 8) + 3] > 0) {
            notes_heard = 1;
        }
    }

    /* Verify music sequencer was active and generating events */
    TEST_ASSERT_TRUE(notes_heard);
    /* Verify music sequencer did NOT corrupt Voices 4-7 */
    TEST_ASSERT_EQ(vcss[0x40 + (4 * 8) + 2], 1); /* Voice 4 is Timbre 1 */
    TEST_ASSERT_EQ(vcss[0x40 + (5 * 8) + 2], 2); /* Voice 5 is Timbre 2 */
    TEST_ASSERT_EQ(vcss[0x40 + (6 * 8) + 2], 2); /* Voice 6 is Timbre 2 */
    TEST_ASSERT_EQ(vcss[0x40 + (7 * 8) + 2], 3); /* Voice 7 is Timbre 3 */
}

int main(void) {
    fprintf(stderr, "=== Running Adversarial Sound Tests ===\n");

    test_march_pitches_and_cycle();
    test_march_acceleration_bounds();
    test_laser_lifecycle_and_isolation();
    test_explosion_priority_and_sweep();
    test_ufo_warble_and_laser_coexistence();
    test_theme_music_sequencer();

    fprintf(stderr, "=== ALL 6 ADVERSARIAL SOUND TESTS PASSED 100% ===\n");
    return 0;
}
