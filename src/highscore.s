; ==============================================================================
; src/highscore.s - High Scores Table Persistence & Sorting (D:INVSCORE.DAT)
; ==============================================================================

.export highscore_init, highscore_load, highscore_save, highscore_check, highscore_insert
.export player_initials, dec_buffer, bin_to_dec_5
.export _player_initials = player_initials
.export _dec_buffer      = dec_buffer

.segment "BSS"
player_initials:        .res 4      ; 3 uppercase ASCII initials + null terminator
dec_buffer:             .res 8      ; 5 decimal digits + null terminator

.segment "RODATA"

score_filename:
        .byte   "D:INVSCORE.DAT"
score_filename_len = 14

default_hiscore_table:
        .byte   'W', 'B', 'B', <10000, >10000   ; Rank 1:  WBB 10,000 ($10, $27)
        .byte   'A', 'A', 'A', <9000,  >9000    ; Rank 2:  AAA  9,000 ($28, $23)
        .byte   'B', 'B', 'B', <8000,  >8000    ; Rank 3:  BBB  8,000 ($40, $1F)
        .byte   'C', 'C', 'C', <7000,  >7000    ; Rank 4:  CCC  7,000 ($58, $1B)
        .byte   'D', 'D', 'D', <6000,  >6000    ; Rank 5:  DDD  6,000 ($70, $17)
        .byte   'E', 'E', 'E', <5000,  >5000    ; Rank 6:  EEE  5,000 ($88, $13)
        .byte   'F', 'F', 'F', <4000,  >4000    ; Rank 7:  FFF  4,000 ($A0, $0F)
        .byte   'G', 'G', 'G', <3000,  >3000    ; Rank 8:  GGG  3,000 ($B8, $0B)
        .byte   'H', 'H', 'H', <2000,  >2000    ; Rank 9:  HHH  2,000 ($D0, $07)
        .byte   'I', 'I', 'I', <1000,  >1000    ; Rank 10: III  1,000 ($E8, $03)

table_pow10_lo:
        .byte   <10000, <1000, <100, <10, <1
table_pow10_hi:
        .byte   >10000, >1000, >100, >10, >1

.segment "CODE"

; ==============================================================================
; highscore_init
; Seed hiscore_table (50 bytes) with canonical defaults (WBB #1 with 10,000 pts)
; ==============================================================================
highscore_init:
        ldx     #0
@copy_loop:
        lda     default_hiscore_table, x
        sta     hiscore_table, x
        inx
        cpx     #50
        bne     @copy_loop

        ; High score session variable = score of Rank 1
        lda     hiscore_table+3
        sta     high_score
        lda     hiscore_table+4
        sta     high_score+1

        ; Default player_initials to "NEW"
        lda     #'N'
        sta     player_initials
        lda     #'E'
        sta     player_initials+1
        lda     #'W'
        sta     player_initials+2
        stz     player_initials+3
        rts

; ==============================================================================
; highscore_load
; Read D:INVSCORE.DAT (50 bytes) via OS API ($E006, $E012, $E009).
; Falls back to highscore_init on error or missing file.
; ==============================================================================
highscore_load:
.ifdef __TEST__
        jmp     highscore_init
.else
        ; Set path pointer and length
        lda     #<score_filename
        sta     path_ptr
        lda     #>score_filename
        sta     path_ptr+1
        lda     #score_filename_len
        sta     path_len

        ; Open channel 1 for reading (OPEN_READ = 0)
        stz     arg1
        lda     #1
        jsr     API_OPEN
        bcs     @fallback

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

        ; Set session high_score
        lda     hiscore_table+3
        sta     high_score
        lda     hiscore_table+4
        sta     high_score+1
        rts

@read_err:
        lda     #1
        jsr     API_CLOSE
@fallback:
        jmp     highscore_init
.endif

; ==============================================================================
; highscore_save
; Write hiscore_table (50 bytes) to D:INVSCORE.DAT via OS API.
; ==============================================================================
highscore_save:
.ifdef __TEST__
        rts
.else
        ; Set path pointer and length
        lda     #<score_filename
        sta     path_ptr
        lda     #>score_filename
        sta     path_ptr+1
        lda     #score_filename_len
        sta     path_len

        ; Open channel 1 for writing (OPEN_WRITE = 1)
        lda     #OPEN_WRITE
        sta     arg1
        lda     #1
        jsr     API_OPEN
        bcs     @save_done

        ; Write 50 bytes from hiscore_table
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

        ; Close channel 1
        lda     #1
        jsr     API_CLOSE
@save_done:
        rts
.endif

; ==============================================================================
; highscore_check
; Check if score in player_score qualifies for top 10
; Returns: Carry SET and A = rank (0..9) if qualified
;          Carry CLEAR and A = $FF if not qualified
; ==============================================================================
highscore_check:
        ldx     #0                      ; rank index 0..9
        ldy     #0                      ; table byte offset 0, 5, 10, ...
@check_loop:
        ; Compare high byte first
        lda     player_score+1
        cmp     hiscore_table + 4, y
        bcc     @next_rank              ; player_score+1 < entry_hi -> less
        bne     @qualifies              ; player_score+1 > entry_hi -> greater
        ; High bytes equal: compare low byte
        lda     player_score
        cmp     hiscore_table + 3, y
        bcc     @next_rank              ; player_score < entry_lo -> less
        beq     @next_rank              ; player_score == entry_lo -> tie loses
@qualifies:
        txa                             ; A = qualifying rank (0..9)
        sec                             ; Carry SET = qualified
        rts

@next_rank:
        iny
        iny
        iny
        iny
        iny                             ; Y += 5
        inx
        cpx     #10
        bne     @check_loop

        ; Did not qualify
        clc                             ; Carry CLEAR = not qualified
        lda     #$FF
        rts

; ==============================================================================
; highscore_insert
; Shift lower ranks down by 1 entry (truncating rank 10), and insert
; player_initials (or "NEW" if uninitialized) and player_score at rank in A (0..9).
; ==============================================================================
highscore_insert:
        sta     hiscore_rank            ; Save rank
        cmp     #10
        bcc     :+
        rts                             ; Rank >= 10: out of range
:
        ; Calculate byte offset of rank: rank * 5
        asl                             ; * 2
        asl                             ; * 4
        clc
        adc     hiscore_rank            ; * 5
        sta     tmp_x                   ; tmp_x = insert_offset (0..45)

        ; If rank == 9, no shifting needed
        lda     hiscore_rank
        cmp     #9
        beq     @do_insert

        ; Shift entries: from byte 44 down to tmp_x, copy table[k] to table[k + 5]
        ldx     #44
@shift_loop:
        lda     hiscore_table, x
        sta     hiscore_table + 5, x
        cpx     tmp_x
        beq     @do_insert
        dex
        bra     @shift_loop

@do_insert:
        ldy     tmp_x                   ; Y = insertion offset

        ; Check if player_initials has valid uppercase initials
        lda     player_initials
        cmp     #'A'
        bcc     @default_initials
        cmp     #'Z'+1
        bcs     @default_initials

        ; Copy player_initials (3 bytes)
        lda     player_initials
        sta     hiscore_table, y
        lda     player_initials+1
        sta     hiscore_table+1, y
        lda     player_initials+2
        sta     hiscore_table+2, y
        bra     @write_score

@default_initials:
        lda     #'N'
        sta     hiscore_table, y
        lda     #'E'
        sta     hiscore_table+1, y
        lda     #'W'
        sta     hiscore_table+2, y

@write_score:
        lda     player_score
        sta     hiscore_table+3, y
        lda     player_score+1
        sta     hiscore_table+4, y

        ; Update high_score session top score
        lda     hiscore_table+3
        sta     high_score
        lda     hiscore_table+4
        sta     high_score+1
        rts

; ==============================================================================
; bin_to_dec_5
; Convert 16-bit integer in tmp1 (low, high) to 5 decimal ASCII digits in dec_buffer
; Inputs: tmp1 (16-bit unsigned integer)
; Outputs: dec_buffer (5 characters + null terminator)
; ==============================================================================
bin_to_dec_5:
        ldx     #0
@digit_loop:
        lda     #'0'
        sta     dec_buffer, x
@sub_loop:
        sec
        lda     tmp1
        sbc     table_pow10_lo, x
        tay                             ; save tentative low result
        lda     tmp1+1
        sbc     table_pow10_hi, x
        bcc     @sub_done               ; underflow: digit complete
        ; valid subtraction
        sta     tmp1+1
        sty     tmp1
        inc     dec_buffer, x
        bra     @sub_loop
@sub_done:
        inx
        cpx     #5
        bne     @digit_loop
        stz     dec_buffer+5            ; null terminator
        rts
