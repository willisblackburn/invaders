# SPDX-License-Identifier: MIT
# Makefile for VC83 Invaders Unit Tests (sim65)
# Follows vc83basic testing strategy

CPU = 65c02
SIM65 = sim65
CL65 = cl65

TEST_TARGET = sim6502
CFG_FILE = sim6502.cfg

SRC_DIR = ../src
VC83_DIR = ../src/vc83
ASSETS_DIR = ../build/assets
BUILD_TESTS_DIR = ../build/tests
PYTHON = python3

CFLAGS = -O --cpu $(CPU) -t $(TEST_TARGET) -C $(CFG_FILE) -I .
ASMFLAGS = --cpu $(CPU) -t $(TEST_TARGET) -C $(CFG_FILE) --asm-include-dir $(SRC_DIR) --asm-include-dir $(VC83_DIR) --asm-include-dir $(ASSETS_DIR) --asm-include-dir .

TESTS = invaders_engine_test \
        collisions_test \
        shields_test \
        scoring_test \
        sound_test \
        vcga_init_test \
        highscore_test \
        m4_adversarial_test \
        m4_stress_test \
        m7_adversarial_test \
        m7_challenger_2_test \
        two_player_test

TEST_BINS = $(addprefix $(BUILD_TESTS_DIR)/, $(TESTS))
TEST_OBJS = $(addprefix $(BUILD_TESTS_DIR)/, $(addsuffix .o, $(TESTS))) $(BUILD_TESTS_DIR)/test_support.o

.DELETE_ON_ERROR:
.PHONY: all test clean

all: $(TEST_BINS)

test: $(addprefix run_, $(TESTS))

run_%: $(BUILD_TESTS_DIR)/%
	@echo "--- Running test: $< ---"
	$(SIM65) --cpu $(CPU) $<
	@echo "--- Test $< PASSED ---"

$(BUILD_TESTS_DIR)/%: $(BUILD_TESTS_DIR)/%.o $(BUILD_TESTS_DIR)/test_support.o $(BUILD_TESTS_DIR)/invaders_tests.o $(CFG_FILE)
	@mkdir -p $(@D)
	$(CL65) --cpu $(CPU) -t $(TEST_TARGET) -C $(CFG_FILE) -o $@ $(filter %.o,$^)

$(TEST_OBJS): $(BUILD_TESTS_DIR)/%.o: %.c test.h
	@mkdir -p $(@D)
	$(CL65) -c $(CFLAGS) -o $@ $<

$(ASSETS_DIR)/invaders_bitmaps.inc: ../tools/generate_assets.py $(wildcard ../assets/*.png)
	@mkdir -p $(ASSETS_DIR)
	$(PYTHON) ../tools/generate_assets.py --outdir $(ASSETS_DIR) --assets-dir ../assets

$(BUILD_TESTS_DIR)/invaders_tests.o: invaders_tests.s c_wrappers.s $(wildcard $(SRC_DIR)/*.s) $(wildcard $(SRC_DIR)/*.inc) $(wildcard $(VC83_DIR)/*.s) $(wildcard $(VC83_DIR)/*.inc) $(ASSETS_DIR)/invaders_bitmaps.inc
	@mkdir -p $(@D)
	$(CL65) -c $(ASMFLAGS) -o $@ $<

clean:
	rm -rf $(BUILD_TESTS_DIR)
