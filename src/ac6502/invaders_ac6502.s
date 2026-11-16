; ==============================================================================
; VC83 INVADERS for AC6502 (PICOVDP + SID + VIA Cartridge Edition)
; Top-Level Translation Unit
; ==============================================================================

.setcpu "65C02"
__AC6502__ = 1

; ------------------------------------------------------------------------------
; 1. System Equates & Macros
; ------------------------------------------------------------------------------
.include "config.inc"
.include "hal.inc"
.include "ac6502.inc"

; ------------------------------------------------------------------------------
; 2. Zero Page ($80-$FF) & BSS ($0800-$3FFF) Memory Layout
; ------------------------------------------------------------------------------
.include "state.inc"

.segment "BSS"
; 320x32 2bpp bitmap buffer for bunker shield collision and rendering (2,560 bytes)
shield_ram_buf:         .res 2560

; ------------------------------------------------------------------------------
; 3. Cartridge Code Segment (.segment "CODE", $C000-$FFF9)
; ------------------------------------------------------------------------------
.segment "CODE"

CartReset:
        sei                         ; Disable interrupts during hardware init
        cld                         ; Clear decimal mode
        ldx     #$FF
        txs                         ; Reset stack pointer to top of page 1

        ; Initialize AC6502 BIOS Kernal, VIA, SID, and CompactFlash
        jsr     KernalInit

        ; Transfer control to shared master game initialization
        jmp     game_boot

; --- Platform-Specific Submodules (ac6502/) ---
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
; 4. CPU Interrupt Trampolines & Hardware Vectors ($FFFA-$FFFF)
; ------------------------------------------------------------------------------
IrqTrampoline:
        jmp     (IRQ_PTR)

NmiTrampoline:
        jmp     (NMI_PTR)

.segment "VECTORS"
        .word   NmiTrampoline       ; $FFFA: NMI vector
        .word   CartReset           ; $FFFC: RESET vector
        .word   IrqTrampoline       ; $FFFE: IRQ/BRK vector
