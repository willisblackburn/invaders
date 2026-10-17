# SPDX-License-Identifier: MIT
# Makefile for VC83 Space Invaders (INVADERS.PRG)

CPU ?= 65c02
PYTHON ?= python3

# Directories
BUILD_DIR = build
SRC_DIR = src
TOOLS_DIR = tools
ASSETS_DIR = $(BUILD_DIR)/assets

# Toolchain flags
ASMFLAGS = --cpu $(CPU) --create-dep $(@:.o=.d) -I $(SRC_DIR) -I $(ASSETS_DIR)
LDFLAGS = -vm -m $(BUILD_DIR)/invaders.map

# Tools
PACK_PRG = $(PYTHON) $(TOOLS_DIR)/pack_prg.py
GEN_ASSETS = $(PYTHON) $(TOOLS_DIR)/generate_assets.py
GEN_SCORE = $(PYTHON) $(TOOLS_DIR)/generate_score_dat.py

# Code size print macro
PRINT_SIZE = @sum=0; \
	for size in $$(awk '/^CODE / { print $$4 }' $(BUILD_DIR)/invaders.map 2>/dev/null); do \
		sum=$$(($$sum + 0x$$size)); \
	done; \
	printf "Invaders Code Size: \$$%X (%d bytes)\n" $$sum $$sum

.PHONY: all clean prg disk test sim-test

# Default target
all: $(BUILD_DIR)/INVADERS.PRG $(BUILD_DIR)/sd.img

prg: $(BUILD_DIR)/INVADERS.PRG

disk: $(BUILD_DIR)/sd.img

# -----------------------------------------------------------------------------
# Asset Blobs (Generated Custom Artwork, Font, Sprites, Palettes)
# -----------------------------------------------------------------------------
$(ASSETS_DIR)/font.bin $(ASSETS_DIR)/tiles.bin $(ASSETS_DIR)/palettes.bin $(ASSETS_DIR)/invaders_bitmaps.inc: $(TOOLS_DIR)/generate_assets.py $(wildcard assets/*.png)
	@mkdir -p $(ASSETS_DIR)
	$(GEN_ASSETS) --outdir $(ASSETS_DIR) --assets-dir assets

# -----------------------------------------------------------------------------
# Compilation & Linking
# -----------------------------------------------------------------------------
$(BUILD_DIR)/invaders.o: $(SRC_DIR)/invaders.s $(wildcard $(SRC_DIR)/*.s) $(wildcard $(SRC_DIR)/*.inc) $(ASSETS_DIR)/invaders_bitmaps.inc
	@mkdir -p $(@D)
	ca65 $(ASMFLAGS) -o $@ $<

$(BUILD_DIR)/invaders.bin: $(BUILD_DIR)/invaders.o invaders.cfg
	@mkdir -p $(@D)
	ld65 -C invaders.cfg $(LDFLAGS) -o $@ $<
	$(PRINT_SIZE)

# -----------------------------------------------------------------------------
# Multi-Segment Executable Packaging
# -----------------------------------------------------------------------------
$(BUILD_DIR)/INVADERS.PRG: $(BUILD_DIR)/invaders.bin \
                          $(ASSETS_DIR)/font.bin \
                          $(ASSETS_DIR)/tiles.bin \
                          $(ASSETS_DIR)/palettes.bin \
                          $(TOOLS_DIR)/pack_prg.py
	@mkdir -p $(@D)
	$(PACK_PRG) -o $@ --entry 0x0800 \
		--code $(BUILD_DIR)/invaders.bin \
		--font $(ASSETS_DIR)/font.bin \
		--tiles $(ASSETS_DIR)/tiles.bin \
		--palettes $(ASSETS_DIR)/palettes.bin
	$(PACK_PRG) --verify $@

# -----------------------------------------------------------------------------
# High Scores Table & SD Disk Image
# -----------------------------------------------------------------------------
$(BUILD_DIR)/INVSCORE.DAT: $(TOOLS_DIR)/generate_score_dat.py
	@mkdir -p $(@D)
	$(GEN_SCORE) -o $@

$(BUILD_DIR)/sd.img: $(BUILD_DIR)/INVADERS.PRG $(BUILD_DIR)/INVSCORE.DAT
	@mkdir -p $(@D)
	rm -f $@
	mformat -C -F -R 32 -T 131072 -i $@ ::
	mcopy -o -i $@ $(BUILD_DIR)/INVADERS.PRG ::INVADERS.PRG
	mcopy -o -i $@ $(BUILD_DIR)/INVSCORE.DAT ::INVSCORE.DAT
	@echo "SD image built successfully: $@ (64MB FAT32)"

# -----------------------------------------------------------------------------
# Unit & Integration Tests (sim65 & Simulator Automation)
# -----------------------------------------------------------------------------
test:
	$(MAKE) -C tests test

sim-test: all
	$(PYTHON) tests/sim_e2e_test.py

# -----------------------------------------------------------------------------
# Housekeeping
# -----------------------------------------------------------------------------
clean:
	rm -rf $(BUILD_DIR)

# Automatic dependency graph inclusion
-include $(wildcard $(BUILD_DIR)/*.d)
