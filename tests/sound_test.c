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

static const unsigned char expected_voice_left[8]  = {55, 56, 53, 54, 65, 52, 57, 71};
static const unsigned char expected_voice_right[8] = {55, 53, 56, 54, 65, 52, 57, 71};

static const unsigned char expected_timbres[128] = {
    /* Timbre 0: MUSIC_ATMOSPHERE ($C080) */
    0x10, 55, 35, 54, 25, 59, 109, 0,
    0x20, 55, 35, 54, 25, 51, 0, 0,
    0, 0, 0, 0xC0, 150, 20, 63, 0,
    0, 0, 0, 0, 0, 0, 0, 0,
    /* Timbre 1: SFX_MARCH ($C0A0) */
    0x20, 61, 25, 0x80, 25, 59, 80, 0,
    0x30, 61, 27, 0x80, 27, 57, 0, 0,
    0, 0, 0, 0xC0, 78, 120, 66, 0,
    0x86, 43, 0, 0, 0, 0, 0, 0,
    /* Timbre 2: SFX_MISSILE_SHOT ($C0C0) */
    0x00, 63, 32, 0x80 | 63, 15, 0, 0, 0,
    0x00, 63, 63, 0x80 | 63, 26, 0, 0, 0,
    63, 0, 0, 0xC0, 70, 130, 95, 0x00,
    0x86, 59, 0, 0, 0, 0, 0, 0,
    /* Timbre 3: SFX_EXPLOSION ($C0E0) */
    0x20, 60, 32, 0x80 | 63, 14, 0, 0, 0,
    0, 63, 32, 63, 32, 0, 0, 0,
    63, 63, 0x1C, 0x80, 220, 0, 67, 0,
    0, 0, 0, 0, 0, 0, 0, 0
};

static const unsigned char expected_ufo_timbre[32] = {
    0x10, 60, 25, 63, 25, 61, 40, 0,
    0x00, 60, 25, 63, 25, 57, 0, 0,
    0, 0, 0, 0xC0, 115, 135, 64, 0,
    0xD7, 72, 0x87, 64, 0, 0, 0, 0
};

static void test_sound_init(void) {
    volatile unsigned char *vcss = (volatile unsigned char *)0xC000;
    int i;
    PRINT_TEST_NAME();

    reset_mock_environment();
    /* Poison all 256 VCSS register bytes ($C000..$C0FF) before sound_init */
    for (i = 0; i < 256; ++i) {
        vcss[i] = 0xAA;
    }

    sound_init();

    /* Master stereo volume should be set to 63 (1.0X unity in DUF4.3+8 (+1)) */
    TEST_ASSERT_EQ(vcss[0x00], 63);   /* VCSS_MASTER_LEFT */
    TEST_ASSERT_EQ(vcss[0x01], 63);   /* VCSS_MASTER_RIGHT */
    /* Phase IRQs disabled, status W1C-cleared ($0F), Mod Controls 1..4 zeroed */
    TEST_ASSERT_EQ(vcss[0x02], 0);    /* VCSS_INT_ENABLE */
    TEST_ASSERT_EQ(vcss[0x03], 0x0F); /* VCSS_INT_STATUS (W1C bits 3:0) */
    TEST_ASSERT_EQ(vcss[0x04], 0);    /* VCSS_MOD_CTRL1 */
    TEST_ASSERT_EQ(vcss[0x05], 0);    /* VCSS_MOD_CTRL2 */
    TEST_ASSERT_EQ(vcss[0x06], 0);    /* VCSS_MOD_CTRL3 */
    TEST_ASSERT_EQ(vcss[0x07], 0);    /* VCSS_MOD_CTRL4 */
    /* Global LFO 1 configured (Triangle, $0831); LFO 2 reset to 0 */
    TEST_ASSERT_EQ(vcss[0x08], 1);    /* VCSS_LFO1_WAVE (WAVE_TRIANGLE) */
    TEST_ASSERT_EQ(vcss[0x09], 0x31); /* VCSS_LFO1_RATE_LO */
    TEST_ASSERT_EQ(vcss[0x0A], 0x08); /* VCSS_LFO1_RATE_HI */
    TEST_ASSERT_EQ(vcss[0x0B], 0);    /* VCSS_LFO2_WAVE */
    TEST_ASSERT_EQ(vcss[0x0C], 0);    /* VCSS_LFO2_RATE_LO */
    TEST_ASSERT_EQ(vcss[0x0D], 0);    /* VCSS_LFO2_RATE_HI */

    /* All 8 voices have velocity = 0, V_MOD = 0, and expected logarithmic stereo mix levels */
    for (i = 0; i < 8; ++i) {
        TEST_ASSERT_EQ(vcss[0x40 + (i * 8) + 3], 0);
        TEST_ASSERT_EQ(vcss[0x40 + (i * 8) + 4], expected_voice_left[i]);
        TEST_ASSERT_EQ(vcss[0x40 + (i * 8) + 5], expected_voice_right[i]);
        TEST_ASSERT_EQ(vcss[0x40 + (i * 8) + 7], 0);
    }

    /* All 4 resident timbres ($C080..$C0FF) match UF4.2 / DUF4.3+8 (+1) presets */
    TEST_ASSERT_MEM_EQ((const void *)(vcss + 0x80), expected_timbres, 128);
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
    volatile unsigned char *voice5 = (volatile unsigned char *)(0xC000 + 0x40 + (5 * 8));
    PRINT_TEST_NAME();

    setup_sound();

    sfx_play_laser();

    /* Laser timer and logarithmic stereo level (52 = 0.406X) should be armed */
    TEST_ASSERT_GT(sfx_laser_timer, 0);
    TEST_ASSERT_EQ(voice5[4], 52);
    TEST_ASSERT_EQ(voice5[5], 52);
}

static void test_ufo_warble_start_stop(void) {
    volatile const unsigned char *vcss = (volatile const unsigned char *)0xC000;
    volatile unsigned char *voice6 = (volatile unsigned char *)(0xC000 + 0x40 + (6 * 8));
    volatile const unsigned char *timbre1 = vcss + 0x80 + (1 * 32);
    PRINT_TEST_NAME();

    setup_sound();

    sfx_start_ufo();
    TEST_ASSERT_EQ(sfx_ufo_state, 1);
    TEST_ASSERT_EQ(voice6[3], 110);  /* V_VELOCITY */
    TEST_ASSERT_EQ(voice6[4], 57);   /* V_LEFT_LVL (0.625X) */
    TEST_ASSERT_EQ(voice6[5], 57);   /* V_RIGHT_LVL (0.625X) */
    TEST_ASSERT_MEM_EQ(timbre1, expected_ufo_timbre, 32);

    sfx_stop_ufo();
    TEST_ASSERT_EQ(sfx_ufo_state, 0);
    TEST_ASSERT_EQ(sfx_ufo_timer, 0);
    TEST_ASSERT_EQ(voice6[3], 0);    /* V_VELOCITY */
    TEST_ASSERT_EQ(voice6[4], 0);    /* V_LEFT_LVL muted before timbre swap */
    TEST_ASSERT_EQ(voice6[5], 0);    /* V_RIGHT_LVL muted before timbre swap */
    TEST_ASSERT_MEM_EQ(timbre1, expected_timbres + 32, 32);

    /* Next UFO start restores stereo levels cleanly */
    sfx_start_ufo();
    TEST_ASSERT_EQ(voice6[4], 57);
    TEST_ASSERT_EQ(voice6[5], 57);
    sfx_stop_ufo();
}

static void test_ufo_explosion_sfx_spiral(void) {
    volatile unsigned char *vcss = (volatile unsigned char *)0xC000;
    volatile unsigned char *voice6 = vcss + 0x40 + (6 * 8);
    volatile unsigned char *voice7 = vcss + 0x40 + (7 * 8);
    volatile unsigned char *timbre1 = vcss + 0x80 + (1 * 32);
    unsigned int prev_pitch;
    unsigned int cur_pitch;
    int step;
    PRINT_TEST_NAME();

    setup_sound();

    sfx_play_ufo_explosion();
    TEST_ASSERT_EQ(sfx_ufo_state, 2);
    TEST_ASSERT_EQ(sfx_ufo_timer, 45);
    TEST_ASSERT_EQ(sfx_explosion_timer, 45);
    TEST_ASSERT_EQ(timbre1[0], 16);  /* UFO warble patch active during spiral */

    /* Voice 6 starts at 1350 (level 57); Voice 7 blasts pitch 90 at +6 dB level 71 */
    prev_pitch = (unsigned int)voice6[0] | ((unsigned int)voice6[1] << 8);
    TEST_ASSERT_EQ(prev_pitch, 1350);
    TEST_ASSERT_EQ(voice6[3], 110);
    TEST_ASSERT_EQ(voice6[4], 57);
    TEST_ASSERT_EQ(voice6[5], 57);
    TEST_ASSERT_EQ(voice7[0], 90);
    TEST_ASSERT_EQ(voice7[1], 0);
    TEST_ASSERT_EQ(voice7[3], 127);
    TEST_ASSERT_EQ(voice7[4], 71);
    TEST_ASSERT_EQ(voice7[5], 71);

    /* Standard invader hit must not override active UFO explosion blast */
    sfx_play_invader_explosion();
    TEST_ASSERT_EQ(sfx_explosion_timer, 45);
    TEST_ASSERT_EQ(voice7[0], 90);

    /* Across 44 ticks, Voice 6 pitch spirals strictly downward with legato commit and mix fades 57..14 */
    for (step = 0; step < 44; ++step) {
        sound_tick();
        TEST_ASSERT_EQ(sfx_ufo_state, 2);
        cur_pitch = (unsigned int)voice6[0] | ((unsigned int)voice6[1] << 8);
        TEST_ASSERT_LT(cur_pitch, prev_pitch);
        TEST_ASSERT_EQ(voice6[3], 0xEE); /* V_VEL_LEGATO | 110 */
        TEST_ASSERT_EQ(voice6[4], (unsigned char)(57 - step));
        TEST_ASSERT_EQ(voice6[5], (unsigned char)(57 - step));
        prev_pitch = cur_pitch;
    }

    /* 45th tick finishes the spiral, mutes Voice 6, and restores march Timbre 1 */
    sound_tick();
    TEST_ASSERT_EQ(sfx_ufo_state, 0);
    TEST_ASSERT_EQ(sfx_ufo_timer, 0);
    TEST_ASSERT_EQ(voice6[3], 0);
    TEST_ASSERT_EQ(voice6[4], 0);
    TEST_ASSERT_EQ(voice6[5], 0);
    TEST_ASSERT_EQ(timbre1[0], 32);
}

static void test_march_paused_during_tank_explosion(void) {
    volatile unsigned char *vcss = (volatile unsigned char *)0xC000;
    volatile unsigned char *voice4 = vcss + 0x40 + (4 * 8);
    PRINT_TEST_NAME();

    setup_sound();
    sound_march_idx = 0;
    sound_march_timer = 0;
    player_die_timer = 70;

    sound_tick();
    TEST_ASSERT_EQ(sound_march_idx, 0);
    TEST_ASSERT_EQ(sound_march_timer, 0);
    TEST_ASSERT_EQ(voice4[3], 0);

    /* Once player_die_timer clears, invader march resumes immediately */
    player_die_timer = 0;
    sound_tick();
    TEST_ASSERT_EQ(sound_march_idx, 1);
    TEST_ASSERT_EQ(sound_march_timer, 55);
    TEST_ASSERT_EQ(voice4[3], 115);
}

static void test_march_suppressed_during_level_intro(void) {
    volatile unsigned char *vcss = (volatile unsigned char *)0xC000;
    volatile unsigned char *voice4 = vcss + 0x40 + (4 * 8);
    PRINT_TEST_NAME();

    setup_sound();
    sound_march_idx = 0;
    sound_march_timer = 0;
    level_intro_timer = LEVEL_INTRO_FRAMES;

    sound_tick();
    TEST_ASSERT_EQ(sound_march_idx, 0);
    TEST_ASSERT_EQ(sound_march_timer, 0);
    TEST_ASSERT_EQ(voice4[3], 0);

    /* Non-zero march timer must also stay frozen while level_intro_timer > 0 */
    sound_march_timer = 10;
    level_intro_timer = 1;
    sound_tick();
    TEST_ASSERT_EQ(sound_march_idx, 0);
    TEST_ASSERT_EQ(sound_march_timer, 10);
    TEST_ASSERT_EQ(voice4[3], 0);

    /* Once level_intro_timer reaches 0, march triggers normally */
    level_intro_timer = 0;
    sound_march_timer = 0;
    sound_tick();
    TEST_ASSERT_EQ(sound_march_idx, 1);
    TEST_ASSERT_EQ(sound_march_timer, 55);
    TEST_ASSERT_EQ(voice4[3], 115);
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
    volatile const unsigned char *timbre3 = (volatile const unsigned char *)(0xC000 + 0x80 + (3 * 32));
    volatile unsigned char *voice7 = (volatile unsigned char *)(0xC000 + 0x40 + (7 * 8));
    PRINT_TEST_NAME();

    setup_sound();

    /* Verify Timbre 3 (SFX_EXPLOSION) UF4.2 rates and DUF4.3+8 (+1) levels */
    TEST_ASSERT_MEM_EQ(timbre3, expected_timbres + (3 * 32), 32);

    /* Trigger invader explosion and verify Voice 7 plays C4 (1429 = 0x0595) at attenuated L/R 55 */
    sfx_play_invader_explosion();
    TEST_ASSERT_EQ(voice7[0], 0x95); /* V_PITCH_LO (<1429) */
    TEST_ASSERT_EQ(voice7[1], 0x05); /* V_PITCH_HI (>1429) */
    TEST_ASSERT_EQ(voice7[3], 127);  /* V_VELOCITY */
    TEST_ASSERT_EQ(voice7[4], 55);   /* V_LEFT_LVL (0.50X) */
    TEST_ASSERT_EQ(voice7[5], 55);   /* V_RIGHT_LVL (0.50X) */

    /* Trigger tank explosion and verify Voice 7 plays pitch 40 at +6 dB L/R 71 */
    sfx_play_tank_explosion();
    TEST_ASSERT_EQ(voice7[0], 40);
    TEST_ASSERT_EQ(voice7[1], 0);
    TEST_ASSERT_EQ(voice7[3], 127);
    TEST_ASSERT_EQ(voice7[4], 71);
    TEST_ASSERT_EQ(voice7[5], 71);
}

static void test_music_mix_by_game_state(void) {
    volatile unsigned char *vcss = (volatile unsigned char *)0xC000;
    static const unsigned char title_left[4]  = {55, 56, 53, 54};
    static const unsigned char title_right[4] = {55, 53, 56, 54};
    static const unsigned char duck_left[4]   = {44, 45, 42, 43};
    static const unsigned char duck_right[4]  = {44, 42, 45, 43};
    unsigned char state;
    int v;
    PRINT_TEST_NAME();

    setup_sound();

    /* Title state (0) sets louder music levels */
    game_state = 0;
    sound_tick();
    for (v = 0; v < 4; ++v) {
        TEST_ASSERT_EQ(vcss[0x40 + (v * 8) + 4], title_left[v]);
        TEST_ASSERT_EQ(vcss[0x40 + (v * 8) + 5], title_right[v]);
    }

    /* Non-title states (1=Play, 2=Initials, 3=Game Over) duck music below Voice 4 march (65) */
    for (state = 1; state <= 3; ++state) {
        game_state = state;
        sound_tick();
        for (v = 0; v < 4; ++v) {
            TEST_ASSERT_EQ(vcss[0x40 + (v * 8) + 4], duck_left[v]);
            TEST_ASSERT_EQ(vcss[0x40 + (v * 8) + 5], duck_right[v]);
        }
        TEST_ASSERT_EQ(vcss[0x40 + (4 * 8) + 4], 65);
        TEST_ASSERT_EQ(vcss[0x40 + (4 * 8) + 5], 65);
    }

    /* Returning to Title (0) restores louder Title mix */
    game_state = 0;
    sound_tick();
    for (v = 0; v < 4; ++v) {
        TEST_ASSERT_EQ(vcss[0x40 + (v * 8) + 4], title_left[v]);
        TEST_ASSERT_EQ(vcss[0x40 + (v * 8) + 5], title_right[v]);
    }
}

int main(void) {
    fprintf(stderr, "=== Running Subsystem 6: Sound Tests ===\n");

    test_sound_init();
    test_march_tempo_formula();
    test_march_4_note_sequence();
    test_laser_sfx_trigger();
    test_ufo_warble_start_stop();
    test_ufo_explosion_sfx_spiral();
    test_march_paused_during_tank_explosion();
    test_march_suppressed_during_level_intro();
    test_sound_tick_timer_decrement();
    test_invader_explosion_sfx();
    test_music_mix_by_game_state();

    fprintf(stderr, "=== Subsystem 6: Sound Tests Complete ===\n");
    return 0;
}
