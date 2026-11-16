/*
 * SPDX-License-Identifier: MIT
 * Shared failure reporting and memory comparison helpers for sim65 unit tests.
 */

#include "test.h"

void test_fail(const char *file, unsigned int line, const char *expr) {
    fprintf(stderr, "  %s:%u: FAILED: assert %s\n", file, line, expr);
    exit(EXIT_FAILURE);
}

void test_fail_op(const char *file, unsigned int line, const char *expr,
                  long actual, long expected) {
    fprintf(stderr,
            "  %s:%u: FAILED: assert %s (actual=%ld [$%lX], expected=%ld [$%lX])\n",
            file, line, expr, actual, actual, expected, expected);
    exit(EXIT_FAILURE);
}

void test_assert_mem_eq(const char *file, unsigned int line,
                        const void *actual, const void *expected,
                        unsigned int length) {
    if (memcmp(actual, expected, length) != 0) {
        const unsigned char *actual_bytes = (const unsigned char *)actual;
        const unsigned char *expected_bytes = (const unsigned char *)expected;
        unsigned int offset;

        for (offset = 0; offset < length; ++offset) {
            if (actual_bytes[offset] != expected_bytes[offset]) {
                break;
            }
        }

        fprintf(stderr,
                "  %s:%u: FAILED: memory mismatch at byte %u of %u (actual=%u [$%02X], expected=%u [$%02X])\n",
                file, line, offset, length,
                (unsigned int)actual_bytes[offset], (unsigned int)actual_bytes[offset],
                (unsigned int)expected_bytes[offset], (unsigned int)expected_bytes[offset]);
        exit(EXIT_FAILURE);
    }
}
