/*
 * tests/vcga_init_test.c - VCGA Register Initialization Unit Tests
 * Verifies that graphics_init() initializes every writable VCGA layer, global,
 * and sprite register ($D000-$D1FF) without leaking stale state from prior
 * programs, and that graphics_hide_gameplay() explicitly disables unused layers.
 */

#include "test.h"

static void test_vcga_full_register_init(void) {
    volatile unsigned char *vcga = (volatile unsigned char *)0xD000;
    volatile unsigned char *sprites = (volatile unsigned char *)0xD100;
    unsigned int offset;
    int layer;
    int sprite;
    PRINT_TEST_NAME();

    reset_mock_environment();

    /* Poison all 512 bytes of VCGA control & sprite registers ($D000-$D1FF) */
    for (offset = 0; offset < 0x200; ++offset) {
        vcga[offset] = 0xA5;
    }

    graphics_init();

    /* 1. Verify all 4 layers have L_HSCROLL=0, L_VSCROLL=0, L_ATTR_OFFSET=0, L_SPRITES_BELOW=0 */
    for (layer = 0; layer < 4; ++layer) {
        unsigned int base = (unsigned int)layer * 0x20;
        TEST_ASSERT_EQ(vcga[base + 16], 0); /* L_HSCROLL */
        TEST_ASSERT_EQ(vcga[base + 17], 0); /* L_VSCROLL */
        TEST_ASSERT_EQ(vcga[base + 18], 0); /* L_ATTR_OFFSET lo */
        TEST_ASSERT_EQ(vcga[base + 19], 0); /* L_ATTR_OFFSET hi */
        TEST_ASSERT_EQ(vcga[base + 20], 0); /* L_SPRITES_BELOW */
    }

    /* Spot-check layer modes and color shifts */
    TEST_ASSERT_EQ(vcga[0x00 + 12], 3);  /* L0: LAYER_MODE_TILEMAP */
    TEST_ASSERT_EQ(vcga[0x00 + 15], 0);  /* L0: L_COLOR_SHIFT = 0 */
    TEST_ASSERT_EQ(vcga[0x20 + 12], 1);  /* L1: LAYER_MODE_BITMAP */
    TEST_ASSERT_EQ(vcga[0x20 + 15], 0);  /* L1: L_COLOR_SHIFT = 0 */
    TEST_ASSERT_EQ(vcga[0x40 + 12], 1);  /* L2: LAYER_MODE_BITMAP */
    TEST_ASSERT_EQ(vcga[0x40 + 15], 0);  /* L2: L_COLOR_SHIFT = 0 */
    TEST_ASSERT_EQ(vcga[0x60 + 12], 1);  /* L3: LAYER_MODE_BITMAP */
    TEST_ASSERT_EQ(vcga[0x60 + 15], 16); /* L3: L_COLOR_SHIFT = 16 */

    /* 2. Verify all writable VCGA global registers ($D080-$D08A) */
    TEST_ASSERT_EQ(vcga[0x80], 0x00); /* VCGA_BG_PALETTE */
    TEST_ASSERT_EQ(vcga[0x81], 0x00); /* VCGA_BG_COLOR */
    TEST_ASSERT_EQ(vcga[0x86], 0x7B); /* VCGA_SPRITE_MELD */
    TEST_ASSERT_EQ(vcga[0x87], 0x00); /* VCGA_IRQ_CTRL (disabled) */
    TEST_ASSERT_EQ(vcga[0x88], 0x01); /* VCGA_IRQ_STATUS (W1C bit 0) */
    TEST_ASSERT_EQ(vcga[0x89], 0x00); /* VCGA_IRQ_LINE lo */
    TEST_ASSERT_EQ(vcga[0x8A], 0x00); /* VCGA_IRQ_LINE hi */

    /* 3. Verify every sprite 0..31 has S_COLOR_SHIFT == 0 (no leaked palette shift) */
    for (sprite = 0; sprite < 32; ++sprite) {
        TEST_ASSERT_EQ(sprites[(sprite * 8) + 7], 0); /* S_COLOR_SHIFT */
    }

    /* 4. Verify missile sprites (8..11) have zeroed coordinates, color shift, and disabled flags */
    for (sprite = 8; sprite <= 11; ++sprite) {
        unsigned int base = (unsigned int)sprite * 8;
        TEST_ASSERT_EQ(sprites[base + 0], 0);    /* S_X lo */
        TEST_ASSERT_EQ(sprites[base + 1], 0);    /* S_X hi */
        TEST_ASSERT_EQ(sprites[base + 2], 0);    /* S_Y lo */
        TEST_ASSERT_EQ(sprites[base + 3], 0);    /* S_Y hi */
        TEST_ASSERT_EQ(sprites[base + 5], 0xCD); /* S_ATTR (transparent, bank 4, pal 3, 4bpp) */
        TEST_ASSERT_EQ(sprites[base + 6], 0x05); /* S_FLAGS (STRETCH_2X, disabled) */
        TEST_ASSERT_EQ(sprites[base + 7], 0);    /* S_COLOR_SHIFT */
    }

    /* 5. Verify unused sprites (28..31) are completely zeroed and disabled */
    for (sprite = 28; sprite < 32; ++sprite) {
        unsigned int base = (unsigned int)sprite * 8;
        unsigned int reg;
        for (reg = 0; reg < 8; ++reg) {
            TEST_ASSERT_EQ(sprites[base + reg], 0);
        }
    }

    /* 6. Verify melded child slots (1..3, 5..7, 13..15, 17..19, 21..23, 25..27) have no poison bytes */
    for (sprite = 0; sprite < 28; ++sprite) {
        unsigned int base = (unsigned int)sprite * 8;
        if (sprite < 8 && (sprite & 3) != 0) {
            TEST_ASSERT_EQ(sprites[base + 0], 0);
            TEST_ASSERT_EQ(sprites[base + 1], 0);
            TEST_ASSERT_EQ(sprites[base + 2], 0);
            TEST_ASSERT_EQ(sprites[base + 3], 0);
            TEST_ASSERT_EQ(sprites[base + 5], 0);
            TEST_ASSERT_EQ(sprites[base + 6], 0);
            TEST_ASSERT_EQ(sprites[base + 7], 0);
        } else if (sprite >= 12 && (sprite & 3) != 0) {
            unsigned int reg;
            for (reg = 0; reg < 8; ++reg) {
                TEST_ASSERT_EQ(sprites[base + reg], 0);
            }
        }
    }

    /* 7. Verify graphics_hide_gameplay explicitly disables unused gameplay layers L1 & L2 */
    graphics_hide_gameplay();
    TEST_ASSERT_EQ(vcga[0x20 + 12], 0); /* L1 L_MODE = LAYER_MODE_OFF */
    TEST_ASSERT_EQ(vcga[0x40 + 12], 0); /* L2 L_MODE = LAYER_MODE_OFF */
}

int main(void) {
    fprintf(stderr, "=== Running VCGA Register Initialization Tests ===\n");
    test_vcga_full_register_init();
    fprintf(stderr, "=== VCGA Register Initialization Tests Complete ===\n");
    return 0;
}
