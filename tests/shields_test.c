/*
 * tests/shields_test.c - Subsystem 3: Shields 2bpp Bitmap & Crater Erosion
 * Tests:
 * - Bunker bitmap initialization in Window A ($A000-$AFFF)
 * - 2bpp pixel read & collision detection
 * - Upward & downward circular crater erosion
 * - Subsequent collision miss through eroded crater holes
 */

#include "test.h"

static void setup_shields(void) {
    reset_mock_environment();
    shields_init();
}

static void test_shields_init(void) {
    volatile unsigned char *shield_vram = (volatile unsigned char *)0xA000;
    int solid_count = 0;
    int i;
    PRINT_TEST_NAME();

    setup_shields();

    /* Count non-zero bytes across the 320x32 (2,560 bytes) shield bitmap */
    for (i = 0; i < 32 * 80; ++i) {
        if (shield_vram[i] != 0) {
            solid_count++;
        }
    }

    /* Pristine bunkers must contain substantial solid pixels */
    TEST_ASSERT_GT(solid_count, 100);
}

static void test_shield_pixel_collision_inside_bunker(void) {
    unsigned char hit;
    PRINT_TEST_NAME();

    setup_shields();

    /* Test center of Bunker 0 (e.g. X = 48, Y = 150) */
    /* Ensure solid pixel */
    *(volatile unsigned char *)(0xA000 + (150 - SHIELD_TOP_Y) * 80 + (48 / 4)) = 0xFF;

    hit = shield_check_collision(48, 150);
    TEST_ASSERT_EQ(hit, 1);
}

static void test_shield_pixel_collision_outside_bunker(void) {
    unsigned char hit;
    PRINT_TEST_NAME();

    setup_shields();

    /* Clear byte at (10, 150) to guarantee empty space */
    *(volatile unsigned char *)(0xA000 + (150 - SHIELD_TOP_Y) * 80 + (10 / 4)) = 0x00;

    hit = shield_check_collision(10, 150);
    TEST_ASSERT_EQ(hit, 0);
}

static void test_shield_collision_outside_y_band(void) {
    unsigned char hit_above;
    unsigned char hit_below;
    PRINT_TEST_NAME();

    setup_shields();

    /* Above shield top (Y < 144) */
    hit_above = shield_check_collision(48, 140);
    TEST_ASSERT_EQ(hit_above, 0);

    /* Below shield bottom (Y > 175) */
    hit_below = shield_check_collision(48, 180);
    TEST_ASSERT_EQ(hit_below, 0);
}

static void test_shield_crater_erosion_upward(void) {
    unsigned int test_x = 48;
    unsigned int test_y = 155;
    unsigned int byte_offset;
    unsigned char hit_before;
    unsigned char hit_after;
    volatile unsigned char *shield_vram = (volatile unsigned char *)0xA000;
    PRINT_TEST_NAME();

    setup_shields();

    byte_offset = (test_y - SHIELD_TOP_Y) * 80 + (test_x / 4);
    shield_vram[byte_offset] = 0xFF;

    hit_before = shield_check_collision(test_x, test_y);
    TEST_ASSERT_EQ(hit_before, 1);

    /* Erode upward crater (type 0) */
    shield_erode_crater(test_x, test_y, 0);

    /* Pixel at center of crater must now be cleared */
    hit_after = shield_check_collision(test_x, test_y);
    TEST_ASSERT_EQ(hit_after, 0);
}

static void test_shield_crater_erosion_downward(void) {
    unsigned int test_x = 112;
    unsigned int test_y = 146;
    unsigned int byte_offset;
    unsigned char hit_before;
    unsigned char hit_after;
    volatile unsigned char *shield_vram = (volatile unsigned char *)0xA000;
    PRINT_TEST_NAME();

    setup_shields();

    byte_offset = (test_y - SHIELD_TOP_Y) * 80 + (test_x / 4);
    shield_vram[byte_offset] = 0xFF;

    hit_before = shield_check_collision(test_x, test_y);
    TEST_ASSERT_EQ(hit_before, 1);

    /* Erode downward crater (type 1) */
    shield_erode_crater(test_x, test_y, 1);

    /* Pixel at center of crater must now be cleared */
    hit_after = shield_check_collision(test_x, test_y);
    TEST_ASSERT_EQ(hit_after, 0);
}

int main(void) {
    fprintf(stderr, "=== Running Subsystem 3: Shields Tests ===\n");

    test_shields_init();
    test_shield_pixel_collision_inside_bunker();
    test_shield_pixel_collision_outside_bunker();
    test_shield_collision_outside_y_band();
    test_shield_crater_erosion_upward();
    test_shield_crater_erosion_downward();

    fprintf(stderr, "=== Subsystem 3: Shields Tests Complete ===\n");
    return 0;
}
