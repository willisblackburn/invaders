; ==============================================================================
; tests/invaders_tests.s - Test Harness Translation Unit for sim65
; Matches vc83basic tests/basic_tests.s strategy.
; ==============================================================================

.setcpu "65C02"

; Define test mode to skip production start entry point
__TEST__ = 1

; ------------------------------------------------------------------------------
; 1. System Equates & Macros
; ------------------------------------------------------------------------------
.include "config.inc"
.include "hal.inc"
.include "os.inc"
.include "vcga.inc"
.include "vcss.inc"
.include "accel.inc"

; ------------------------------------------------------------------------------
; 2. Game Zero Page & BSS Allocation for sim65 Test Target
; ------------------------------------------------------------------------------
.include "state.inc"

; ------------------------------------------------------------------------------
; 3. Code Inclusions
; ------------------------------------------------------------------------------
.segment "CODE"
.include "artwork.s"
.include "graphics.s"
.include "sound.s"
.include "io.s"
.include "invaders_engine.s"
.include "player.s"
.include "missiles.s"
.include "explosions.s"
.include "shields.s"
.include "collisions.s"
.include "highscore.s"
.include "title.s"
.include "game.s"

.include "c_wrappers.s"
