; ==============================================================================
; VC83 INVADERS for VC83 Retrocomputer
; Top-Level Translation Unit
; ==============================================================================

.setcpu "65C02"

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
; 2. Zero Page ($00-$FF) & BSS ($0400-$07FF) Memory Layout
; ------------------------------------------------------------------------------
.segment "ZEROPAGE"

; Reserve hardware registers ($00-$1F) and OS / Kernal / FAT32 ($20-$7F)
zp_hardware_reserved:   .res $20    ; $00-$1F (Banks, Bus Accelerator)
zp_os_api_reserved:     .res $60    ; $20-$7F (OS Kernal, I/O scratch, and FAT32 driver through $6B)

.include "state.inc"

; ------------------------------------------------------------------------------
; 3. Code Segment (.segment "CODE")
; ------------------------------------------------------------------------------
.segment "CODE"

.ifndef __TEST__
; Executable Start Entry Point (loaded at $0800 by OS EXEC)
start:
        sei                         ; Disable interrupts
        cld                         ; Clear decimal mode
        ldx     #$FF
        txs                         ; Reset stack pointer to top of page 1

        ; Setup CPU Banking Windows
        lda     #BANK_SHIELDS       ; $81 -> Window A ($A000-$AFFF)
        sta     BANK_SELECT_A
        lda     #BANK_VCSS          ; $C0 -> Window C ($C000-$CFFF)
        sta     BANK_SELECT_C
        lda     #BANK_VCGA          ; $B0 -> Window D ($D000-$DFFF)
        sta     BANK_SELECT_D

        ; Initialize Bus Accelerator (8bpp byte mode, resets steps=1, fracs=0, mask=0)
        stz     MODE

        ; Transfer control to master game initialization
        jmp     game_boot
.endif

; --- Platform-Specific Submodules (vc83/) ---
.include "artwork.s"
.include "graphics.s"
.include "sound.s"
.include "io.s"

; --- Shared Engine Submodules (src/) ---
.include "invaders_engine.s"
.include "player.s"
.include "missiles.s"
.include "explosions.s"
.include "shields.s"
.include "collisions.s"
.include "highscore.s"
.include "title.s"
.include "game.s"

; ------------------------------------------------------------------------------
; 4. Read-Only Data Segment (.segment "RODATA")
; ------------------------------------------------------------------------------
.segment "RODATA"
