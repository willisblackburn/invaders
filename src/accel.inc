; ==============================================================================
; src/accel.inc - VC83 Bus Accelerator Zero-Page Registers & Macros
; Mapped directly into CPU Zero Page ($04-$1F)
; ==============================================================================

DST_DATA            = $04       ; Destination data read/write
DST_DATA_INC        = $05       ; Destination data read/write with auto-step
DST_ADDR            = $06       ; 3 bytes: offset_l, offset_h, segment
DST_STEP            = $09       ; 2 bytes: signed Q16.3 byte step
DST_FRAC            = $0B       ; 1 byte: sub-pixel bit fraction
SRC_DATA            = $0C       ; Source data read/write
SRC_DATA_INC        = $0D       ; Source data read/write with auto-step
SRC_ADDR            = $0E       ; 3 bytes: offset_l, offset_h, segment
DST_LINE_ERROR      = $0E       ; Hardware Line mode: 24-bit error term
SRC_STEP            = $11       ; 2 bytes: signed Q16.3 byte step
DST_LINE_DIAG_STEP  = $11       ; Hardware Line mode: diagonal step
SRC_FRAC            = $13       ; 1 byte: sub-pixel bit fraction
DST_LINE_DIAG_FRAC  = $13       ; Hardware Line mode: diagonal fraction
DST_MASK            = $14       ; Bitmask for COPY_SRC_DST writes
COPY_SRC_DST        = $15       ; Single-instruction block copy transfer
MODE                = $16       ; Mode register (writing resets steps & fracs)
MUL_A               = $18       ; 2 bytes: 16-bit unsigned multiplicand A
MUL_B               = $1A       ; 2 bytes: 16-bit unsigned multiplier B
MUL_C               = $1C       ; 3 bytes: 24-bit unsigned accumulator C
MUL_RESULT          = $1C       ; 4 bytes: 32-bit unsigned product A * B + C
MUL_TO_DST          = $1F       ; Write strobe: copies MUL_RESULT[15:0] to DST_ADDR

; Bus Accelerator Modes
MODE_8BPP           = $00
MODE_4BPP           = $01
MODE_2BPP           = $02
MODE_1BPP           = $03
MODE_LINE_BIT       = $04

; Helper Macros
.macro set_dst_ptr addr_word, seg_byte
    lda #<(addr_word)
    sta DST_ADDR
    lda #>(addr_word)
    sta DST_ADDR+1
    lda #(seg_byte)
    sta DST_ADDR+2
.endmacro

.macro set_src_ptr addr_word, seg_byte
    lda #<(addr_word)
    sta SRC_ADDR
    lda #>(addr_word)
    sta SRC_ADDR+1
    lda #(seg_byte)
    sta SRC_ADDR+2
.endmacro
