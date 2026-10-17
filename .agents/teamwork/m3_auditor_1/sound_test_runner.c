/*
 * Standalone 65C02 Sound Test Runner for sim65
 * Executes actual compiled 65C02 assembly routines from src/sound.s
 */

#include <stdio.h>
#include <assert.h>
#include <string.h>

extern void sound_init(void);
extern void sound_tick(void);
extern void sfx_play_march(void);
extern void sfx_play_laser(void);
extern void sfx_start_ufo(void);
extern void sfx_stop_ufo(void);
extern void sfx_play_invader_explosion(void);
extern void sfx_play_tank_explosion(void);

extern unsigned char game_state;
extern unsigned char invaders_alive_cnt;
extern unsigned char sound_march_tempo;
extern unsigned char sound_march_timer;
extern unsigned char sound_march_idx;
extern unsigned char sfx_laser_timer;
extern unsigned char sfx_explosion_timer;
extern unsigned char sfx_ufo_state;

#define VCSS ((volatile unsigned char *)0xC000)

static void test_init_and_timbres(void) {
    int v;
    printf("1. Testing sound_init and hardware register initialization...\n");
    sound_init();

    /* Master volumes */
    assert(VCSS[0x00] == 128);
    assert(VCSS[0x01] == 128);

    /* LFO1 */
    assert(VCSS[0x08] == 1); /* Triangle */
    assert(VCSS[0x09] == 0x31); /* Rate LO */
    assert(VCSS[0x0A] == 0x08); /* Rate HI */

    /* All 8 voices velocity = 0 */
    for (v = 0; v < 8; ++v) {
        assert(VCSS[0x40 + (v * 8) + 3] == 0);
    }

    /* Voice Styles */
    assert((VCSS[0x40 + (0 * 8) + 2] & 3) == 0); /* Timbre 0 */
    assert((VCSS[0x40 + (1 * 8) + 2] & 3) == 0);
    assert((VCSS[0x40 + (2 * 8) + 2] & 3) == 0);
    assert((VCSS[0x40 + (3 * 8) + 2] & 3) == 0);
    assert((VCSS[0x40 + (4 * 8) + 2] & 3) == 1); /* Timbre 1 */
    assert((VCSS[0x40 + (5 * 8) + 2] & 3) == 2); /* Timbre 2 */
    assert((VCSS[0x40 + (6 * 8) + 2] & 3) == 2); /* Timbre 2 */
    assert((VCSS[0x40 + (7 * 8) + 2] & 3) == 3); /* Timbre 3 */

    /* Voice Panning */
    assert(VCSS[0x40 + (0 * 8) + 4] == 45);  /* Left */
    assert(VCSS[0x40 + (0 * 8) + 5] == 45);  /* Right */
    assert(VCSS[0x40 + (1 * 8) + 4] == 50);
    assert(VCSS[0x40 + (1 * 8) + 5] == 35);
    assert(VCSS[0x40 + (2 * 8) + 4] == 35);
    assert(VCSS[0x40 + (2 * 8) + 5] == 50);
    assert(VCSS[0x40 + (3 * 8) + 4] == 40);
    assert(VCSS[0x40 + (3 * 8) + 5] == 40);
    assert(VCSS[0x40 + (4 * 8) + 4] == 110);
    assert(VCSS[0x40 + (4 * 8) + 5] == 110);
    assert(VCSS[0x40 + (5 * 8) + 4] == 120);
    assert(VCSS[0x40 + (5 * 8) + 5] == 120);
    assert(VCSS[0x40 + (6 * 8) + 4] == 90);
    assert(VCSS[0x40 + (6 * 8) + 5] == 90);
    assert(VCSS[0x40 + (7 * 8) + 4] == 127);
    assert(VCSS[0x40 + (7 * 8) + 5] == 127);

    /* Timbre 0 (Music Atmosphere): $C080 */
    assert(VCSS[0x80 + 0] == 0x10); /* Tri */
    assert(VCSS[0x80 + 1] == 220);
    assert(VCSS[0x80 + 2] == 140);
    assert(VCSS[0x80 + 3] == 60);
    assert(VCSS[0x80 + 4] == 100);
    assert(VCSS[0x80 + 5] == 100);
    assert((VCSS[0x80 + 6] | (VCSS[0x80 + 7] << 8)) == 109);
    assert(VCSS[0x80 + 19] == 0xC0); /* Filter LPF Stage 2 En */
    assert(VCSS[0x80 + 20] == 150);

    /* Timbre 1 (March Bass): $C0A0 */
    assert(VCSS[0xA0 + 0] == 0x30); /* Square */
    assert(VCSS[0xA0 + 1] == 255);
    assert(VCSS[0xA0 + 2] == 115);
    assert(VCSS[0xA0 + 3] == 0x80); /* Auto-release */
    assert(VCSS[0xA0 + 4] == 115);
    assert(VCSS[0xA0 + 5] == 127);
    assert(VCSS[0xA0 + 19] == 0xC0);
    assert(VCSS[0xA0 + 20] == 175);
    assert(VCSS[0xA0 + 21] == 45);

    /* Timbre 2 (Laser / UFO): $C0C0 */
    assert(VCSS[0xC0 + 0] == 0x34); /* Square 25% pulse */
    assert(VCSS[0xC0 + 1] == 255);
    assert(VCSS[0xC0 + 3] == 127);
    assert(VCSS[0xC0 + 9] == 255);
    assert(VCSS[0xC0 + 10] == 140);
    assert(VCSS[0xC0 + 11] == 0x80);
    assert(VCSS[0xC0 + 19] == 0x00); /* Filter bypass */
    assert(VCSS[0xC0 + 24] == 0xD4); /* Slot 1 Route (EG2 -> Detune1) */
    assert(VCSS[0xC0 + 25] == 110);  /* Depth +110 */
    assert(VCSS[0xC0 + 26] == 0xD5); /* Slot 2 Route (LFO1 -> Detune1) */
    assert(VCSS[0xC0 + 27] == 70);   /* Depth +70 */

    /* Timbre 3 (Explosion): $C0E0 */
    assert(VCSS[0xE0 + 0] == 0x20);  /* Saw */
    assert(VCSS[0xE0 + 5] == 110);
    assert(VCSS[0xE0 + 16] == 127);  /* Noise */
    assert(VCSS[0xE0 + 19] == 0xC0);
    assert(VCSS[0xE0 + 20] == 130);
    assert(VCSS[0xE0 + 21] == 75);
    assert(VCSS[0xE0 + 22] == 110);

    printf("  [PASS] sound_init and timbres verified.\n");
}

static void test_march_sequence(void) {
    unsigned int pitch;
    printf("2. Testing 4-note descending march sequencer...\n");
    sound_init();
    sound_march_idx = 0;

    /* Note 0: Bb1 ($013E = 318) */
    sfx_play_march();
    pitch = VCSS[0x40 + (4 * 8) + 0] | (VCSS[0x40 + (4 * 8) + 1] << 8);
    assert(pitch == 318);
    assert(VCSS[0x40 + (4 * 8) + 3] == 120);
    assert(sound_march_idx == 1);

    /* Note 1: A1 ($012C = 300) */
    sfx_play_march();
    pitch = VCSS[0x40 + (4 * 8) + 0] | (VCSS[0x40 + (4 * 8) + 1] << 8);
    assert(pitch == 300);
    assert(sound_march_idx == 2);

    /* Note 2: Ab1 ($011B = 283) */
    sfx_play_march();
    pitch = VCSS[0x40 + (4 * 8) + 0] | (VCSS[0x40 + (4 * 8) + 1] << 8);
    assert(pitch == 283);
    assert(sound_march_idx == 3);

    /* Note 3: G1 ($010B = 267) */
    sfx_play_march();
    pitch = VCSS[0x40 + (4 * 8) + 0] | (VCSS[0x40 + (4 * 8) + 1] << 8);
    assert(pitch == 267);
    assert(sound_march_idx == 0); /* Wrap to 0 */

    printf("  [PASS] 4-note march sequence Bb1->A1->Ab1->G1 verified.\n");
}

static void test_laser_sfx(void) {
    int f;
    unsigned int pitch;
    printf("3. Testing player laser SFX and timer expiration...\n");
    sound_init();
    sfx_play_laser();

    pitch = VCSS[0x40 + (5 * 8) + 0] | (VCSS[0x40 + (5 * 8) + 1] << 8);
    assert(pitch == 1604); /* NOTE_D4 */
    assert(VCSS[0x40 + (5 * 8) + 3] == 127);
    assert(sfx_laser_timer == 10);

    /* Step 9 frames */
    for (f = 0; f < 9; ++f) {
        sound_tick();
        assert(VCSS[0x40 + (5 * 8) + 3] == 127);
    }

    /* 10th frame: should mute */
    sound_tick();
    assert(sfx_laser_timer == 0);
    assert(VCSS[0x40 + (5 * 8) + 3] == 0);

    printf("  [PASS] Laser SFX triggers at vel 127 and cleanly mutes at frame 10.\n");
}

static void test_ufo_sfx(void) {
    int f;
    unsigned int pitch;
    printf("4. Testing mystery UFO continuous warble...\n");
    sound_init();
    sfx_start_ufo();

    pitch = VCSS[0x40 + (6 * 8) + 0] | (VCSS[0x40 + (6 * 8) + 1] << 8);
    assert(pitch == 2403); /* NOTE_A4 */
    assert(VCSS[0x40 + (6 * 8) + 3] == 110);
    assert(sfx_ufo_state == 1);

    /* Step 20 frames: should continue playing */
    for (f = 0; f < 20; ++f) {
        sound_tick();
        assert(VCSS[0x40 + (6 * 8) + 3] == 110);
    }

    /* Stop UFO */
    sfx_stop_ufo();
    assert(sfx_ufo_state == 0);
    assert(VCSS[0x40 + (6 * 8) + 3] == 0);

    printf("  [PASS] UFO warble sustains continuously and mutes upon sfx_stop_ufo.\n");
}

static void test_explosions(void) {
    int f;
    unsigned char c1, c2;
    printf("5. Testing explosions & filter sweeps...\n");
    sound_init();

    /* Invader explosion: 8 frames noise burst */
    sfx_play_invader_explosion();
    assert(sfx_explosion_timer == 8);
    assert(VCSS[0x40 + (7 * 8) + 3] == 127);
    assert(VCSS[0x80 + (3 * 32) + 20] == 130);

    for (f = 0; f < 7; ++f) {
        sound_tick();
        assert(VCSS[0x40 + (7 * 8) + 3] == 127);
    }
    sound_tick(); /* 8th frame: muting */
    assert(sfx_explosion_timer == 0);
    assert(VCSS[0x40 + (7 * 8) + 3] == 0);
    assert(VCSS[0x80 + (3 * 32) + 20] == 130);

    /* Tank explosion: 70 frames rumble with filter sweep */
    sfx_play_tank_explosion();
    assert(sfx_explosion_timer == 70);
    assert(VCSS[0x40 + (7 * 8) + 3] == 127);
    assert(VCSS[0x80 + (3 * 32) + 20] == 160);

    c1 = VCSS[0x80 + (3 * 32) + 20];
    for (f = 0; f < 25; ++f) {
        sound_tick();
    }
    c2 = VCSS[0x80 + (3 * 32) + 20];
    assert(c2 < c1); /* Cutoff must have swept downwards */

    /* Run remaining frames */
    for (f = 0; f < 45; ++f) {
        sound_tick();
    }
    assert(sfx_explosion_timer == 0);
    assert(VCSS[0x40 + (7 * 8) + 3] == 0);
    assert(VCSS[0x80 + (3 * 32) + 20] == 130); /* Reset to 130 */

    printf("  [PASS] Invader & Tank explosions verified with dynamic filter sweeps.\n");
}

static void test_march_acceleration(void) {
    int f;
    printf("6. Testing dynamic march acceleration in sound_tick...\n");
    sound_init();
    game_state = 1; /* Gameplay */
    invaders_alive_cnt = 55;
    sound_march_timer = 55;

    /* Advance 54 frames: no march yet */
    for (f = 0; f < 54; ++f) {
        sound_tick();
    }
    assert(sound_march_idx == 0);

    /* Frame 55: note 0 triggers, next interval becomes 55 */
    sound_tick();
    assert(sound_march_idx == 1);
    assert(sound_march_tempo == 55);
    assert(sound_march_timer == 55);

    /* Reduce invaders to 10 */
    invaders_alive_cnt = 10;
    for (f = 0; f < 55; ++f) {
        sound_tick();
    }
    assert(sound_march_idx == 2);
    assert(sound_march_tempo == 10);
    assert(sound_march_timer == 10);

    /* Reduce invaders to 1: clamp to 4 */
    invaders_alive_cnt = 1;
    for (f = 0; f < 10; ++f) {
        sound_tick();
    }
    assert(sound_march_idx == 3);
    assert(sound_march_tempo == 4);
    assert(sound_march_timer == 4);

    /* Next note after 4 frames */
    for (f = 0; f < 4; ++f) {
        sound_tick();
    }
    assert(sound_march_idx == 0);
    assert(sound_march_tempo == 4);

    printf("  [PASS] Dynamic march tempo acceleration and floor clamp verified.\n");
}

int main(void) {
    printf("=== Starting Standalone 65C02 Sound Engine Verification under sim65 ===\n");
    test_init_and_timbres();
    test_march_sequence();
    test_laser_sfx();
    test_ufo_sfx();
    test_explosions();
    test_march_acceleration();
    printf("=== ALL STANDALONE 65C02 SOUND TESTS PASSED 100% ===\n");
    return 0;
}
