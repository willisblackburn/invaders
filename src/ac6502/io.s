; ==============================================================================
; ac6502/io.s - AC6502 Input (Joystick + VIA Keyboard), VBlank, & CF Persistence
; ==============================================================================

.export hal_wait_vblank, hal_read_input, hal_flush_keys, hal_get_key
.export hal_exit_to_system, hal_hiscore_load, hal_hiscore_save

.segment "BSS"
ac_last_key:            .res 1          ; Buffered ASCII/control key for hal_get_key
ac_left_hold:           .res 1          ; Hold frames for ASCII-encoder Left fallback
ac_right_hold:          .res 1          ; Hold frames for ASCII-encoder Right fallback
ac_pulse_mask:          .res 1          ; Single-frame input bits from latest keystroke
ac_frame_polled:        .res 1          ; 1 if hardware input has already been polled this frame
ac_cached_input:        .res 1          ; Cached input bitmask for the current frame
ac_base_pa:             .res 1          ; Baseline Port A reading when all matrix columns = $FF

.segment "RODATA"
ac_score_filename:
        .asciiz "INVSCORE.DAT"

.segment "CODE"

; ==============================================================================
; hal_wait_vblank - Poll PICOVDP Status Register ($9C01) for Vertical Blank (b7)
; ==============================================================================
hal_wait_vblank:
        stz     ac_frame_polled         ; New frame: allow fresh hardware input poll
@wait:
        lda     VC_STATUS
        and     #$80
        beq     @wait
        rts

; ==============================================================================
; ac_poll_keys - Poll VIA Keyboard Encoders (CB1/CA1) and BIOS Input Buffer
; Populates ac_last_key, ac_left_hold, ac_right_hold, and ac_pulse_mask.
; Must be called BEFORE KBDisable / ReadJoystick.
; ==============================================================================
ac_poll_keys:
        stz     ac_pulse_mask

        lda     HW_PRESENT
        and     #HW_GPIO
        beq     @check_bios_buf

        ; 1. Matrix keyboard encoder on VIA Port B (CB1)
        lda     GPIO_IFR
        and     #GPIO_INT_CB1
        beq     @check_ps2
        lda     GPIO_PORTB              ; Reading Port B clears CB1
        jsr     ac_process_key_byte

@check_ps2:
        ; 2. PS/2 keyboard encoder on VIA Port A (CA1)
        lda     GPIO_IFR
        and     #GPIO_INT_CA1
        beq     @check_bios_buf
        lda     GPIO_PORTA              ; Reading Port A clears CA1
        jsr     ac_process_key_byte

@check_bios_buf:
        ; 3. Also check BIOS ring buffer ($0200) in case keys arrived via IRQ/serial
        jsr     BufferSize
        beq     @poll_done
        jsr     ReadBuffer
        jsr     ac_process_key_byte
@poll_done:
        rts

; Process one key byte in A
ac_process_key_byte:
        cmp     #0
        beq     @done

        ; Normalize AC6502 arrow keys ($1C left, $1D right) to engine KEY_CODE_*
        cmp     #$1C
        bne     :+
        lda     #KEY_CODE_LEFT
        sta     ac_last_key
        lda     ac_pulse_mask
        ora     #INPUT_LEFT
        sta     ac_pulse_mask
        rts
:
        cmp     #$1D
        bne     :+
        lda     #KEY_CODE_RIGHT
        sta     ac_last_key
        lda     ac_pulse_mask
        ora     #INPUT_RIGHT
        sta     ac_pulse_mask
        rts
:
        ; Store raw ASCII key for hal_get_key (Initials entry)
        sta     ac_last_key

        cmp     #$1B                    ; ESC
        bne     :+
        lda     ac_pulse_mask
        ora     #INPUT_ESC
        sta     ac_pulse_mask
        rts
:
        cmp     #$0D                    ; ENTER
        bne     :+
        lda     ac_pulse_mask
        ora     #(INPUT_FIRE | INPUT_ENTER)
        sta     ac_pulse_mask
        rts
:
        cmp     #' '                    ; SPACE
        bne     :+
        lda     ac_pulse_mask
        ora     #INPUT_FIRE
        sta     ac_pulse_mask
        rts
:
        cmp     #$1E                    ; Cursor Up -> Fire
        beq     @pulse_fire

        ; Case-fold letters to lowercase for WASD gameplay controls
        ora     #$20
        cmp     #'a'
        bne     :+
        lda     ac_pulse_mask
        ora     #INPUT_LEFT
        sta     ac_pulse_mask
        rts
:
        cmp     #'d'
        bne     :+
        lda     ac_pulse_mask
        ora     #INPUT_RIGHT
        sta     ac_pulse_mask
        rts
:
        cmp     #'w'
        bne     @done
@pulse_fire:
        lda     ac_pulse_mask
        ora     #INPUT_FIRE
        sta     ac_pulse_mask
@done:
        rts

; Helper: Select 1 matrix column on Port B and return active-high row bits on Port A
; that were pulled low specifically by selecting this column.
ac_read_matrix_col:
        sta     GPIO_PORTB
        lda     GPIO_ORA                ; Read Port A without clearing CA1 handshake
        eor     ac_base_pa
        and     ac_base_pa
        rts

; ==============================================================================
; hal_read_input - Return combined Joystick + Live Keyboard Matrix + Encoder mask
; Cached per VBlank frame so multiple calls within the same frame never drop pulses.
; Outputs: A = INPUT_LEFT | INPUT_RIGHT | INPUT_FIRE | INPUT_ESC | INPUT_ENTER
; ==============================================================================
hal_read_input:
        lda     ac_frame_polled
        beq     @poll_now
        lda     ac_cached_input
        rts

@poll_now:
        lda     #1
        sta     ac_frame_polled

        ; 1. Poll keyboard encoders before disabling them for raw port reads
        jsr     ac_poll_keys
        lda     ac_pulse_mask
        tay                             ; Y accumulates output bitmask

        ; 2. Read Joysticks and Live 8x8 Keyboard Matrix if GPIO card is present
        lda     HW_PRESENT
        and     #HW_GPIO
        bne     :+
        jmp     @done
:
        phy
        jsr     KBDisable               ; Release both encoders and wait 100 us to settle
        ply

        ; Deselect all matrix columns ($FF) before reading raw Joystick ports
        lda     #$FF
        sta     GPIO_PORTB
        lda     GPIO_ORA                ; Port A (Joystick 2 active-low)
        sta     ac_base_pa              ; Save baseline for 8x8 keyboard matrix scan
        lda     active_player
        bne     @joy_p2
        lda     GPIO_PORTB              ; Port B (Joystick 1 active-low)
        bra     @joy_decode
@joy_p2:
        lda     ac_base_pa              ; Port A (Joystick 2 active-low)
@joy_decode:
        eor     #$FF                    ; Active-low -> Active-high (%RLDUYXBA)
        tax                             ; X = active-high joystick bits

        ; Bit 6: Left
        and     #%01000000
        beq     :+
        tya
        ora     #INPUT_LEFT
        tay
:
        ; Bit 7: Right
        txa
        and     #%10000000
        beq     :+
        tya
        ora     #INPUT_RIGHT
        tay
:
        ; Bits 0, 1, 4: A, B, or Up -> Fire
        txa
        and     #%00010011
        beq     :+
        tya
        ora     #INPUT_FIRE
        tay
:
        ; Bit 3: Y -> Enter
        txa
        and     #%00001000
        beq     :+
        tya
        ora     #INPUT_ENTER
        tay
:
        ; Bit 2: X -> ESC
        txa
        and     #%00000100
        beq     :+
        tya
        ora     #INPUT_ESC
        tay
:
        ; --- Scan Live 8x8 Keyboard Matrix (zero repeat delay, full rollover) ---
        ; Column 7 ($7F): PA7 = Right Arrow ($80), PA6 = Up Arrow ($40), PA3 = 'a' ($08)
        lda     #$7F
        jsr     ac_read_matrix_col
        tax
        and     #$80                    ; Right Arrow
        beq     :+
        tya
        ora     #INPUT_RIGHT
        tay
:       txa
        and     #$40                    ; Up Arrow
        beq     :+
        tya
        ora     #INPUT_FIRE
        tay
:       txa
        and     #$08                    ; 'a'
        beq     :+
        tya
        ora     #INPUT_LEFT
        tay
:
        ; Column 5 ($DF): PA7 = Left Arrow ($80)
        lda     #$DF
        jsr     ac_read_matrix_col
        and     #$80
        beq     :+
        tya
        ora     #INPUT_LEFT
        tay
:
        ; Column 3 ($F7): PA7 = Space ($80)
        lda     #$F7
        jsr     ac_read_matrix_col
        and     #$80
        beq     :+
        tya
        ora     #INPUT_FIRE
        tay
:
        ; Column 1 ($FD): PA4 = 'd' ($10), PA2 = 'w' ($04)
        lda     #$FD
        jsr     ac_read_matrix_col
        tax
        and     #$10                    ; 'd'
        beq     :+
        tya
        ora     #INPUT_RIGHT
        tay
:       txa
        and     #$04                    ; 'w'
        beq     :+
        tya
        ora     #INPUT_FIRE
        tay
:
        ; Column 2 ($FB): PA5 = Enter ($20)
        lda     #$FB
        jsr     ac_read_matrix_col
        and     #$20
        beq     :+
        tya
        ora     #(INPUT_FIRE | INPUT_ENTER)
        tay
:
        ; Column 6 ($BF): PA1 = Escape ($02)
        lda     #$BF
        jsr     ac_read_matrix_col
        and     #$02
        beq     :+
        tya
        ora     #INPUT_ESC
        tay
:
        ; Deselect all matrix columns ($FF) and re-enable keyboard encoders
        lda     #$FF
        sta     GPIO_PORTB
        phy
        jsr     KBEnable
        ply

@done:
        sty     ac_cached_input
        tya                             ; Return mask in A (updates Z flag)
        rts

; ==============================================================================
; hal_flush_keys - Clear keyboard state and drain pending VIA / BIOS keys
; ==============================================================================
hal_flush_keys:
        jsr     ac_poll_keys
        stz     ac_last_key
        stz     ac_left_hold
        stz     ac_right_hold
        stz     ac_pulse_mask
        stz     ac_frame_polled
        stz     ac_cached_input
        rts

; ==============================================================================
; hal_get_key - Pop 1 ASCII/control key for Initials Entry
; Outputs: A = key code (0 if none, Z flag set if 0)
; ==============================================================================
hal_get_key:
        jsr     ac_poll_keys
        lda     ac_last_key
        stz     ac_last_key
        cmp     #0                      ; Ensure Z flag reflects A
        rts

; ==============================================================================
; hal_exit_to_system - Silence SID and restart cartridge cleanly
; ==============================================================================
hal_exit_to_system:
        jsr     SidSilence
        jmp     CartReset

; ==============================================================================
; hal_hiscore_load - Load 50-byte INVSCORE.DAT from CompactFlash if present
; Outputs: Carry CLEAR on success, Carry SET on error
; ==============================================================================
hal_hiscore_load:
        lda     HW_PRESENT
        and     #HW_CF
        beq     @no_cf

        lda     #<ac_score_filename
        sta     STR_PTR
        lda     #>ac_score_filename
        sta     STR_PTR+1
        lda     #<hiscore_table
        sta     FS_IO_ADDR
        lda     #>hiscore_table
        sta     FS_IO_ADDR+1
        jsr     FsLoadFileAddr
        bcs     @no_cf

        ; Verify loaded size is at least 50 bytes
        lda     FS_FILE_SIZE+1
        bne     @ok
        lda     FS_FILE_SIZE
        cmp     #50
        bcc     @no_cf
@ok:
        clc
        rts
@no_cf:
        sec
        rts

; ==============================================================================
; hal_hiscore_save - Save 50-byte hiscore_table to INVSCORE.DAT on CompactFlash
; ==============================================================================
hal_hiscore_save:
        lda     HW_PRESENT
        and     #HW_CF
        beq     @done

        lda     #<ac_score_filename
        sta     STR_PTR
        lda     #>ac_score_filename
        sta     STR_PTR+1
        lda     #<hiscore_table
        sta     FS_IO_ADDR
        lda     #>hiscore_table
        sta     FS_IO_ADDR+1
        lda     #50
        sta     FS_FILE_SIZE
        stz     FS_FILE_SIZE+1
        jsr     FsSaveFileAddr
@done:
        rts
