# SPDX-License-Identifier: MIT
# Makefile for Space Invaders (VC83 & AC6502 Editions)

CPU ?= 65c02
PYTHON ?= python3

# Source Directories
SRC_DIR = src
VC83_SRC_DIR = $(SRC_DIR)/vc83
AC6502_SRC_DIR = $(SRC_DIR)/ac6502
TOOLS_DIR = tools

# Build Directories
BUILD_DIR = build
ASSETS_DIR = $(BUILD_DIR)/assets
VC83_BUILD_DIR = $(BUILD_DIR)/vc83
AC6502_BUILD_DIR = $(BUILD_DIR)/ac6502

# Toolchain flags
VC83_ASMFLAGS = --cpu $(CPU) --create-dep $(@:.o=.d) -I $(SRC_DIR) -I $(VC83_SRC_DIR) -I $(ASSETS_DIR)
AC6502_ASMFLAGS = --cpu $(CPU) --create-dep $(@:.o=.d) -I $(SRC_DIR) -I $(AC6502_SRC_DIR) -I $(ASSETS_DIR)
VC83_LDFLAGS = -vm -m $(VC83_BUILD_DIR)/invaders_vc83.map
AC6502_LDFLAGS = -vm -m $(AC6502_BUILD_DIR)/invaders_ac6502.map

# Tools
PACK_PRG = $(PYTHON) $(TOOLS_DIR)/pack_prg.py
GEN_ASSETS = $(PYTHON) $(TOOLS_DIR)/generate_assets.py
GEN_SCORE = $(PYTHON) $(TOOLS_DIR)/generate_score_dat.py

# Code size print macros
PRINT_VC83_SIZE = @sum=0; \
	for size in $$(awk '/^CODE / { print $$4 }' $(VC83_BUILD_DIR)/invaders_vc83.map 2>/dev/null); do \
		sum=$$(($$sum + 0x$$size)); \
	done; \
	printf "VC83 Invaders Code Size:   \$$%X (%d bytes)\n" $$sum $$sum

PRINT_AC6502_SIZE = @sum=0; \
	for size in $$(awk '/^(CODE|RODATA) / { print $$4 }' $(AC6502_BUILD_DIR)/invaders_ac6502.map 2>/dev/null); do \
		sum=$$(($$sum + 0x$$size)); \
	done; \
	printf "AC6502 Cartridge ROM Used: \$$%X (%d / 16378 bytes)\n" $$sum $$sum

.PHONY: all clean vc83 ac6502 test sim-test ac6502-test

# Default target builds both VC83 and AC6502 artifacts
all: vc83 ac6502

vc83: $(VC83_BUILD_DIR)/INVADERS.PRG $(VC83_BUILD_DIR)/invaders.img

ac6502: $(AC6502_BUILD_DIR)/Invaders.crt

# -----------------------------------------------------------------------------
# Asset Blobs (Generated Custom Artwork, Font, Sprites, Palettes)
# -----------------------------------------------------------------------------
$(ASSETS_DIR)/font.bin $(ASSETS_DIR)/tiles.bin $(ASSETS_DIR)/palettes.bin $(ASSETS_DIR)/invaders_bitmaps.inc $(ASSETS_DIR)/ac6502_assets.inc: $(TOOLS_DIR)/generate_assets.py $(wildcard assets/*.png)
	@mkdir -p $(ASSETS_DIR)
	$(GEN_ASSETS) --outdir $(ASSETS_DIR) --assets-dir assets

# -----------------------------------------------------------------------------
# VC83 Compilation, Linking, Packaging & SD Disk Image (build/vc83/)
# -----------------------------------------------------------------------------
$(VC83_BUILD_DIR)/invaders_vc83.o: $(VC83_SRC_DIR)/invaders_vc83.s $(wildcard $(SRC_DIR)/*.s) $(wildcard $(SRC_DIR)/*.inc) $(wildcard $(VC83_SRC_DIR)/*.s) $(wildcard $(VC83_SRC_DIR)/*.inc) $(ASSETS_DIR)/invaders_bitmaps.inc
	@mkdir -p $(@D)
	ca65 $(VC83_ASMFLAGS) -o $@ $<

$(VC83_BUILD_DIR)/invaders_vc83.bin: $(VC83_BUILD_DIR)/invaders_vc83.o $(VC83_SRC_DIR)/vc83.cfg
	@mkdir -p $(@D)
	ld65 -C $(VC83_SRC_DIR)/vc83.cfg $(VC83_LDFLAGS) -o $@ $<
	$(PRINT_VC83_SIZE)

$(VC83_BUILD_DIR)/INVADERS.PRG: $(VC83_BUILD_DIR)/invaders_vc83.bin \
                                $(ASSETS_DIR)/font.bin \
                                $(ASSETS_DIR)/tiles.bin \
                                $(ASSETS_DIR)/palettes.bin \
                                $(TOOLS_DIR)/pack_prg.py
	@mkdir -p $(@D)
	$(PACK_PRG) -o $@ --entry 0x0800 \
		--code $(VC83_BUILD_DIR)/invaders_vc83.bin \
		--font $(ASSETS_DIR)/font.bin \
		--tiles $(ASSETS_DIR)/tiles.bin \
		--palettes $(ASSETS_DIR)/palettes.bin
	$(PACK_PRG) --verify $@

$(VC83_BUILD_DIR)/INVSCORE.DAT: $(TOOLS_DIR)/generate_score_dat.py
	@mkdir -p $(@D)
	$(GEN_SCORE) -o $@

$(VC83_BUILD_DIR)/invaders.img: $(VC83_BUILD_DIR)/INVADERS.PRG $(VC83_BUILD_DIR)/INVSCORE.DAT
	@mkdir -p $(@D)
	rm -f $@
	mformat -C -F -R 32 -T 131072 -i $@ ::
	mcopy -o -i $@ $(VC83_BUILD_DIR)/INVADERS.PRG ::INVADERS.PRG
	mcopy -o -i $@ $(VC83_BUILD_DIR)/INVSCORE.DAT ::INVSCORE.DAT
	@echo "SD image built successfully: $@ (64MB FAT32)"

# -----------------------------------------------------------------------------
# AC6502 Cartridge Compilation & Linking (build/ac6502/Invaders.crt)
# -----------------------------------------------------------------------------
$(AC6502_BUILD_DIR)/invaders_ac6502.o: $(AC6502_SRC_DIR)/invaders_ac6502.s $(wildcard $(SRC_DIR)/*.s) $(wildcard $(SRC_DIR)/*.inc) $(wildcard $(AC6502_SRC_DIR)/*.s) $(wildcard $(AC6502_SRC_DIR)/*.inc) $(ASSETS_DIR)/invaders_bitmaps.inc $(ASSETS_DIR)/ac6502_assets.inc
	@mkdir -p $(@D)
	ca65 $(AC6502_ASMFLAGS) -o $@ $<

$(AC6502_BUILD_DIR)/Invaders.crt: $(AC6502_BUILD_DIR)/invaders_ac6502.o $(AC6502_SRC_DIR)/ac6502.cfg
	@mkdir -p $(@D)
	ld65 -C $(AC6502_SRC_DIR)/ac6502.cfg $(AC6502_LDFLAGS) -o $@ $<
	$(PRINT_AC6502_SIZE)

# -----------------------------------------------------------------------------
# Unit & Integration Tests (sim65 & Simulator Automation)
# -----------------------------------------------------------------------------
test:
	$(MAKE) -C tests test

sim-test: vc83
	$(PYTHON) tests/sim_e2e_test.py

ac6502-test: ac6502
	$(PYTHON) tests/ac6502_e2e_test.py

# -----------------------------------------------------------------------------
# Housekeeping
# -----------------------------------------------------------------------------
clean:
	rm -rf $(BUILD_DIR)

# Automatic dependency graph inclusion
-include $(wildcard $(VC83_BUILD_DIR)/*.d) $(wildcard $(AC6502_BUILD_DIR)/*.d)
