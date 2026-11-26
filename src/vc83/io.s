; ==============================================================================
; vc83/io.s - VC83 Platform I/O, Input, VBlank, High-Score Persistence, & Shields
; ==============================================================================

.export hal_wait_vblank, hal_read_input, hal_flush_keys, hal_get_key
.export hal_exit_to_system, hal_hiscore_load, hal_hiscore_save
.export hal_select_shields, hal_sync_shields, hal_sync_shield_crater

.segment "RODATA"

vc83_basic_prg:
        .byte   "B:START.PRG"
vc83_basic_prg_len = * - vc83_basic_prg

vc83_score_filename:
        .byte   "INVSCORE.DAT"
vc83_score_filename_len = * - vc83_score_filename

.segment "CODE"

; ==============================================================================
; hal_wait_vblank - Wait for next 60 Hz vertical blank via VCGA_FRAME_CNT
; ==============================================================================
hal_wait_vblank:
        lda     #BANK_VCGA
        sta     BANK_SELECT_D
        lda     VCGA_FRAME_CNT
@vblank_wait:
        cmp     VCGA_FRAME_CNT
        beq     @vblank_wait
        rts

; ==============================================================================
; hal_read_input - Poll VC83 Hardware Keyboard Matrix ($E0000)
; Outputs: A = bitmask of INPUT_LEFT | INPUT_RIGHT | INPUT_FIRE | INPUT_ESC | INPUT_ENTER
; ==============================================================================
hal_read_input:
        lda     #BANK_KEYBOARD
        sta     BANK_SELECT_D

        ldy     #0                      ; Accumulate input mask in Y

        ; Left Arrow: Key 48 (Reg $D08C bit 0)
        lda     $D08C
        and     #$01
        beq     :+
        tya
        ora     #INPUT_LEFT
        tay
:
        ; Right Arrow: Key 50 (Reg $D08C bit 2)
        lda     $D08C
        and     #$04
        beq     :+
        tya
        ora     #INPUT_RIGHT
        tay
:
        ; Space (Reg $D08B bit 5) or Left Shift (Reg $D089 bit 7)
        lda     $D08B
        and     #$20
        bne     @fire_set
        lda     $D089
        bpl     :+
@fire_set:
        tya
        ora     #INPUT_FIRE
        tay
:
        ; ESC: Key 1 (Reg $D086 bit 1)
        lda     $D086
        and     #$02
        beq     :+
        tya
        ora     #INPUT_ESC
        tay
:
        ; Enter: Key 64 (Reg $D08E bit 0)
        lda     $D08E
        and     #$01
        beq     :+
        tya
        ora     #INPUT_ENTER
        tay
:
        ; Active-Player Atari Joystick GPIO ($E0A11 = Joy 1, $E0B11 = Joy 2, active-low)
        lda     active_player
        bne     @read_joy2
        lda     JOY1_GPIO_IN
        bra     @decode_joy
@read_joy2:
        lda     JOY2_GPIO_IN
@decode_joy:
        eor     #$FF                    ; Active-low -> Active-high
        tax

        and     #JOY_BIT_LEFT
        beq     :+
        tya
        ora     #INPUT_LEFT
        tay
:
        txa
        and     #JOY_BIT_RIGHT
        beq     :+
        tya
        ora     #INPUT_RIGHT
        tay
:
        txa
        and     #JOY_BIT_FIRE
        beq     :+
        tya
        ora     #INPUT_FIRE
        tay
:
        ; Restore Window D to VCGA Registers ($B0000)
        lda     #BANK_VCGA
        sta     BANK_SELECT_D
        tya                             ; Return bitmask in A (sets Z flag)
        rts

; ==============================================================================
; hal_flush_keys - Drain VC83 Hardware Keyboard FIFO
; ==============================================================================
hal_flush_keys:
        lda     #BANK_KEYBOARD
        sta     BANK_SELECT_D
@flush_fifo:
        lda     $D080
        and     #$7F
        beq     @fifo_flushed
        lda     $D081
        bra     @flush_fifo
@fifo_flushed:
        lda     #BANK_VCGA
        sta     BANK_SELECT_D
        rts

; ==============================================================================
; hal_get_key - Pop 1 ASCII/control key from VC83 Hardware Keyboard FIFO
; Outputs: A = key code (0 if none, Z flag set if 0)
; ==============================================================================
hal_get_key:
        lda     #BANK_KEYBOARD
        sta     BANK_SELECT_D
        lda     $D080
        and     #$7F
        beq     @no_fifo_key
        ldy     $D081
        lda     #BANK_VCGA
        sta     BANK_SELECT_D
        tya                             ; Sets Z=0
        rts
@no_fifo_key:
        lda     #BANK_VCGA
        sta     BANK_SELECT_D
        lda     #0                      ; Sets Z=1
        rts

; ==============================================================================
; hal_exit_to_system - Silence VCSS, hide VCGA layers, close files, exec BASIC
; ==============================================================================
hal_exit_to_system:
        ; Silence all VCSS voices
        lda     #BANK_VCSS
        sta     BANK_SELECT_C
        ldx     #0
@silence_vcss:
        stz     VCSS_VOICE_BASE + V_VELOCITY, x
        txa
        clc
        adc     #VOICE_STRIDE
        tax
        cmp     #(8 * VOICE_STRIDE)
        bcc     @silence_vcss

        ; Hide gameplay layers/sprites and custom Layer 0/3 before reloading BASIC
        jsr     graphics_hide_gameplay
        stz     VCGA_L0_BASE + L_MODE
        stz     VCGA_L3_BASE + L_MODE

        ; Close I/O channels 0..6 so BASIC's startup can open Channel 0 for CHARSET.DAT
        ldx     #0
@close_ch_loop:
        phx
        jsr     API_CLOSE
        plx
        inx
        cpx     #7
        bcc     @close_ch_loop

        lda     #<vc83_basic_prg
        sta     path_ptr
        lda     #>vc83_basic_prg
        sta     path_ptr+1
        lda     #vc83_basic_prg_len
        sta     path_len
        jsr     API_EXEC
        jmp     ($FFFC)

; ==============================================================================
; hal_hiscore_load - Load 50-byte INVSCORE.DAT into hiscore_table via OS API
; Outputs: Carry CLEAR on success, Carry SET on error
; ==============================================================================
hal_hiscore_load:
        lda     #<vc83_score_filename
        sta     path_ptr
        lda     #>vc83_score_filename
        sta     path_ptr+1
        lda     #vc83_score_filename_len
        sta     path_len

        ; Open channel 1 for reading (OPEN_READ = 0)
        stz     arg1
        lda     #1
        jsr     API_OPEN
        bcs     @load_err

        ; Read 50 bytes into hiscore_table buffer
        lda     #<hiscore_table
        sta     io_ptr
        lda     #>hiscore_table
        sta     io_ptr+1
        stz     io_seg                  ; Segment 0 (RAM)
        lda     #50
        sta     io_len
        stz     io_len+1
        lda     #1
        jsr     API_READ
        bcs     @read_err

        ; Close channel 1
        lda     #1
        jsr     API_CLOSE
        clc
        rts

@read_err:
        lda     #1
        jsr     API_CLOSE
@load_err:
        sec
        rts

; ==============================================================================
; hal_hiscore_save - Save 50-byte hiscore_table to INVSCORE.DAT via OS API
; ==============================================================================
hal_hiscore_save:
        lda     #<vc83_score_filename
        sta     path_ptr
        lda     #>vc83_score_filename
        sta     path_ptr+1
        lda     #vc83_score_filename_len
        sta     path_len

        lda     #OPEN_CREATE
        sta     arg1
        lda     #1
        jsr     API_OPEN
        bcs     @save_done

        lda     #<hiscore_table
        sta     io_ptr
        lda     #>hiscore_table
        sta     io_ptr+1
        stz     io_seg
        lda     #50
        sta     io_len
        stz     io_len+1
        lda     #1
        jsr     API_WRITE

        lda     #1
        jsr     API_CLOSE
@save_done:
        rts

; ==============================================================================
; Shield Buffer Banking & Sync Hooks (VC83 maps Layer 1 VRAM directly at $A000)
; ==============================================================================
hal_select_shields:
        lda     #BANK_SHIELDS
        sta     BANK_SELECT_A
        rts

hal_sync_shields:
hal_sync_shield_crater:
        rts
