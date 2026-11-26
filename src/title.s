; ==============================================================================
; src/title.s - Title Screen Rendering, Attract Mode, & Initial Entry UI
; ==============================================================================

.export title_screen_init, title_screen_update
.export initials_screen_init, initials_screen_update
.export game_over_init, game_over_update
.export hud_redraw_gameplay, hud_update_lives, hud_update_score
.export level_banner_show, level_banner_clear
.export str_score1, str_hiscore, str_score2, str_zeros

.segment "RODATA"

str_score1:             .asciiz "SCORE<1>"
str_hiscore:            .asciiz "HI-SCORE"
str_score2:             .asciiz "SCORE<2>"
str_zeros:              .asciiz "0000"
str_level_prefix:       .byte   "LEVEL "

.ifdef __AC6502__
str_title_header:
        .asciiz "* SPACE INVADERS *"
.else
str_title_header:
        .asciiz "* VC83 INVADERS *"
.endif
str_score_adv_hdr:
        .asciiz "*SCORE ADVANCES*"
str_hiscore_hdr:
        .asciiz "RANK  SCORE  NAME"

str_ufo_pts:
        .byte   TILE_ICON_UFO, "  =? MYSTERY", 0
str_squid_pts:
        .byte   TILE_ICON_SQUID, "  =30 POINTS", 0
str_crab_pts:
        .byte   TILE_ICON_CRAB, "  =20 POINTS", 0
str_octo_pts:
        .byte   TILE_ICON_OCTO, "  =10 POINTS", 0

str_press_space:
        .asciiz "PRESS SPACE TO PLAY"
str_spaces_19:
        .asciiz "                   "
str_mode_1p:
        .asciiz "[1 PLAYER]   2 PLAYERS "
str_mode_2p:
        .asciiz " 1 PLAYER   [2 PLAYERS]"
str_player_prefix:
        .byte   "PLAYER "
str_dash_level:
        .byte   " - LEVEL "
str_player1_hdr:
        .asciiz "PLAYER 1"
str_player2_hdr:
        .asciiz "PLAYER 2"
.ifdef __AC6502__
str_esc_exit:
        .asciiz "ESC TO RESET SYSTEM"
.else
str_esc_exit:
        .asciiz "ESC TO EXIT TO BASIC"
.endif

str_great_score:
        .asciiz "GREAT SCORE: "
str_enter_initials:
        .asciiz "ENTER YOUR INITIALS"
str_initials_help1:
        .asciiz "A-Z: TYPE       ENTER: CONFIRM"
str_initials_help2:
        .asciiz "ARROWS: CYCLE   SPACE: CONFIRM"

str_game_over:
        .asciiz "   GAME OVER   "
str_game_over_cont:
        .asciiz "PRESS SPACE OR ESC TO CONTINUE"

.segment "CODE"

; ==============================================================================
; title_screen_init
; Clear Layer 0 text tilemap and render Title screen, score advances table,
; top 10 high scores table, and prompts.
; ==============================================================================
title_screen_init:
        lda     #20
        sta     key_debounce
        stz     key_debounce+1

        stz     active_player
        lda     num_players
        cmp     #2
        beq     :+
        lda     #1
        sta     num_players
:
        stz     title_blink_timer
        stz     level_intro_timer
        stz     str_level_banner

        jsr     sfx_stop_ufo
        stz     ufo_active
        jsr     update_ufo_sprite

.ifndef __TEST__
        jsr     graphics_hide_gameplay
        jsr     hal_flush_keys

        ; 1. Clear rows 2..23 on Layer 0 with transparent TILE_SPACE ($20)
        lda     #2
        ldx     #23
        jsr     clear_l0_rows

        ; 2. Render HUD headers
        ; Row 0: SCORE<1> (Col 2), HI-SCORE (Col 16), SCORE<2> (Col 30)
        lda     #<str_score1
        sta     ptr1
        lda     #>str_score1
        sta     ptr1+1
        lda     #2
        ldx     #0
        jsr     draw_string_l0

        lda     #<str_hiscore
        sta     ptr1
        lda     #>str_hiscore
        sta     ptr1+1
        lda     #16
        ldx     #0
        jsr     draw_string_l0

        lda     #<str_score2
        sta     ptr1
        lda     #>str_score2
        sta     ptr1+1
        lda     #30
        ldx     #0
        jsr     draw_string_l0

        ; Row 1: p1_score (Col 4), high_score (Col 18), p2_score or 0000 (Col 32)
        lda     p1_score
        sta     tmp1
        lda     p1_score+1
        sta     tmp1+1
        jsr     bin_to_dec_5
        lda     #<dec_buffer
        sta     ptr1
        lda     #>dec_buffer
        sta     ptr1+1
        lda     #4
        ldx     #1
        jsr     draw_string_l0

        lda     high_score
        sta     tmp1
        lda     high_score+1
        sta     tmp1+1
        jsr     bin_to_dec_5
        lda     #<dec_buffer
        sta     ptr1
        lda     #>dec_buffer
        sta     ptr1+1
        lda     #18
        ldx     #1
        jsr     draw_string_l0

        lda     num_players
        cmp     #2
        bne     @title_p2_zeros
        lda     p2_score
        sta     tmp1
        lda     p2_score+1
        sta     tmp1+1
        jsr     bin_to_dec_5
        lda     #<dec_buffer
        sta     ptr1
        lda     #>dec_buffer
        sta     ptr1+1
        bra     @title_draw_p2
@title_p2_zeros:
        lda     #<str_zeros
        sta     ptr1
        lda     #>str_zeros
        sta     ptr1+1
@title_draw_p2:
        lda     #32
        ldx     #1
        jsr     draw_string_l0

        ; Row 3: "* VC83 INVADERS *"
        lda     #<str_title_header
        sta     ptr1
        lda     #>str_title_header
        sta     ptr1+1
        lda     #11
        ldx     #3
        jsr     draw_string_l0

        ; Row 5: Column Headers
        ; Left Col 2: "*SCORE ADVANCES*"
        lda     #<str_score_adv_hdr
        sta     ptr1
        lda     #>str_score_adv_hdr
        sta     ptr1+1
        lda     #2
        ldx     #5
        jsr     draw_string_l0

        ; Right Col 21: "RANK  SCORE  NAME"
        lda     #<str_hiscore_hdr
        sta     ptr1
        lda     #>str_hiscore_hdr
        sta     ptr1+1
        lda     #21
        ldx     #5
        jsr     draw_string_l0

        ; Rows 7..10: Score Advances Table
        lda     #<str_ufo_pts
        sta     ptr1
        lda     #>str_ufo_pts
        sta     ptr1+1
        lda     #2
        ldx     #7
        jsr     draw_string_l0

        lda     #<str_squid_pts
        sta     ptr1
        lda     #>str_squid_pts
        sta     ptr1+1
        lda     #2
        ldx     #8
        jsr     draw_string_l0

        lda     #<str_crab_pts
        sta     ptr1
        lda     #>str_crab_pts
        sta     ptr1+1
        lda     #2
        ldx     #9
        jsr     draw_string_l0

        lda     #<str_octo_pts
        sta     ptr1
        lda     #>str_octo_pts
        sta     ptr1+1
        lda     #2
        ldx     #10
        jsr     draw_string_l0

        ; Rows 7..16: Top 10 High Scores Table
        stz     loop_cnt                ; Rank index 0..9
@table_row_loop:
        ; 1. Draw Rank Number at Col 21, Row 7 + loop_cnt
        lda     loop_cnt
        cmp     #9
        beq     @rank_10
        ; Ranks 1..9: " 1. "
        lda     #' '
        sta     dec_buffer
        lda     loop_cnt
        clc
        adc     #'1'
        sta     dec_buffer+1
        lda     #'.'
        sta     dec_buffer+2
        lda     #' '
        sta     dec_buffer+3
        stz     dec_buffer+4
        bra     @draw_rank
@rank_10:
        lda     #'1'
        sta     dec_buffer
        lda     #'0'
        sta     dec_buffer+1
        lda     #'.'
        sta     dec_buffer+2
        lda     #' '
        sta     dec_buffer+3
        stz     dec_buffer+4

@draw_rank:
        lda     #<dec_buffer
        sta     ptr1
        lda     #>dec_buffer
        sta     ptr1+1
        lda     #21
        ldx     loop_cnt
        inx
        inx
        inx
        inx
        inx
        inx
        inx                             ; Row = loop_cnt + 7
        jsr     draw_string_l0

        ; 2. Draw 5-digit decimal score at Col 26
        ; Calculate table offset: loop_cnt * 5
        lda     loop_cnt
        asl
        asl
        clc
        adc     loop_cnt                ; A = loop_cnt * 5
        tay
        lda     hiscore_table + 3, y
        sta     tmp1
        lda     hiscore_table + 4, y
        sta     tmp1+1
        jsr     bin_to_dec_5

        ; Suppress leading zero if score < 10000
        lda     dec_buffer
        cmp     #'0'
        bne     :+
        lda     #' '
        sta     dec_buffer
:
        lda     #<dec_buffer
        sta     ptr1
        lda     #>dec_buffer
        sta     ptr1+1
        lda     #26
        ldx     loop_cnt
        inx
        inx
        inx
        inx
        inx
        inx
        inx                             ; Row = loop_cnt + 7
        jsr     draw_string_l0

        ; 3. Draw 3-letter initials at Col 33
        lda     loop_cnt
        asl
        asl
        clc
        adc     loop_cnt
        tay
        lda     hiscore_table, y
        sta     dec_buffer
        lda     hiscore_table + 1, y
        sta     dec_buffer+1
        lda     hiscore_table + 2, y
        sta     dec_buffer+2
        stz     dec_buffer+3

        lda     #<dec_buffer
        sta     ptr1
        lda     #>dec_buffer
        sta     ptr1+1
        lda     #33
        ldx     loop_cnt
        inx
        inx
        inx
        inx
        inx
        inx
        inx                             ; Row = loop_cnt + 7
        jsr     draw_string_l0

        inc     loop_cnt
        lda     loop_cnt
        cmp     #10
        beq     :+
        jmp     @table_row_loop
:
        ; Row 18: 1 PLAYER / 2 PLAYERS selector
        jsr     title_draw_mode_selector

        ; Prompts
        ; Row 19: "PRESS SPACE TO PLAY"
        lda     #<str_press_space
        sta     ptr1
        lda     #>str_press_space
        sta     ptr1+1
        lda     #10
        ldx     #19
        jsr     draw_string_l0

        ; Row 21: "ESC TO EXIT TO BASIC"
        lda     #<str_esc_exit
        sta     ptr1
        lda     #>str_esc_exit
        sta     ptr1+1
        lda     #10
        ldx     #21
        jsr     draw_string_l0
.endif
        rts

; Draw the 1 PLAYER / 2 PLAYERS selector centered on Row 18
title_draw_mode_selector:
.ifndef __TEST__
        lda     num_players
        cmp     #2
        beq     @draw_2p
        lda     #<str_mode_1p
        sta     ptr1
        lda     #>str_mode_1p
        sta     ptr1+1
        bra     @draw_sel
@draw_2p:
        lda     #<str_mode_2p
        sta     ptr1
        lda     #>str_mode_2p
        sta     ptr1+1
@draw_sel:
        lda     #8
        ldx     #18
        jsr     draw_string_l0
.endif
        rts

; ==============================================================================
; title_screen_update
; Update prompt blinking, poll mode selection ('1'/'2' or Left/Right),
; Space/Enter/Fire (start game), and ESC (reload BASIC).
; ==============================================================================
title_screen_update:
.ifndef __TEST__
        inc     title_blink_timer
        lda     title_blink_timer
        and     #$20                    ; Toggle every 32 frames (~0.5s)
        beq     @show_prompt
        lda     #<str_spaces_19
        sta     ptr1
        lda     #>str_spaces_19
        sta     ptr1+1
        bra     @draw_prompt
@show_prompt:
        lda     #<str_press_space
        sta     ptr1
        lda     #>str_press_space
        sta     ptr1+1
@draw_prompt:
        lda     #10
        ldx     #19
        jsr     draw_string_l0
.endif

        ; Check direct '1' / '2' keystrokes via HAL FIFO
        jsr     hal_get_key
        beq     @poll_input
        cmp     #'1'
        bne     @check_key_2
        lda     #1
        sta     num_players
        jsr     title_draw_mode_selector
        bra     @poll_input
@check_key_2:
        cmp     #'2'
        bne     @poll_input
        lda     #2
        sta     num_players
        jsr     title_draw_mode_selector

@poll_input:
        ; Poll Input via Platform HAL
        jsr     hal_read_input
        pha

        ; 1. Check Space / Fire / Enter
        and     #(INPUT_FIRE | INPUT_ENTER)
        beq     @check_debounced

        ; Start active game
        pla
        jsr     game_start_playing
        rts

@check_debounced:
        ; Check debounce timer before processing Left/Right toggle or ESC
        lda     key_debounce
        beq     :+
        dec     key_debounce
        pla
        rts
:
        ; 2. Check Left / Right to toggle 1P / 2P mode
        pla
        pha
        and     #(INPUT_LEFT | INPUT_RIGHT)
        beq     @check_esc
        lda     num_players
        eor     #3                      ; Toggle 1 <-> 2
        sta     num_players
        lda     #15
        sta     key_debounce
        jsr     title_draw_mode_selector
        pla
        rts

@check_esc:
        ; 3. Check ESC
        pla
        and     #INPUT_ESC
        beq     @no_key

        ; ESC pressed on Title: exit to system / BASIC
.ifndef __TEST__
        jmp     hal_exit_to_system
.endif
        rts

@no_key:
        rts

; ==============================================================================
; initials_screen_init
; Setup Layer 0 for Initial Entry UI
; ==============================================================================
initials_screen_init:
        stz     hiscore_char_idx
        lda     #'A'
        sta     hiscore_cursor_char
        sta     player_initials
        sta     player_initials+1
        sta     player_initials+2
        stz     player_initials+3
        stz     title_blink_timer
        stz     level_intro_timer
        stz     str_level_banner
        lda     #20
        sta     key_debounce
        stz     key_debounce+1

        jsr     sfx_stop_ufo
        stz     ufo_active
        jsr     update_ufo_sprite

.ifndef __TEST__
        jsr     graphics_hide_gameplay

        ; Drain keyboard queue so keys pressed during gameplay are discarded
        jsr     hal_flush_keys
.endif

        ; Clear rows 5..22 on Layer 0
        lda     #5
        ldx     #22
        jsr     clear_l0_rows

        ; In 2-player mode, display "PLAYER 1" or "PLAYER 2" on Row 6
        lda     num_players
        cmp     #2
        bne     @initials_no_player_hdr
        lda     active_player
        bne     @initials_p2_hdr
        lda     #<str_player1_hdr
        sta     ptr1
        lda     #>str_player1_hdr
        sta     ptr1+1
        bra     @initials_draw_hdr
@initials_p2_hdr:
        lda     #<str_player2_hdr
        sta     ptr1
        lda     #>str_player2_hdr
        sta     ptr1+1
@initials_draw_hdr:
        lda     #16
        ldx     #6
        jsr     draw_string_l0
@initials_no_player_hdr:

        ; Row 7: "GREAT SCORE: XXXXX"
        lda     #<str_great_score
        sta     ptr1
        lda     #>str_great_score
        sta     ptr1+1
        lda     #11
        ldx     #7
        jsr     draw_string_l0

        ; Display player_score
        lda     player_score
        sta     tmp1
        lda     player_score+1
        sta     tmp1+1
        jsr     bin_to_dec_5
        lda     #<dec_buffer
        sta     ptr1
        lda     #>dec_buffer
        sta     ptr1+1
        lda     #24
        ldx     #7
        jsr     draw_string_l0

        ; Row 9: "ENTER YOUR INITIALS"
        lda     #<str_enter_initials
        sta     ptr1
        lda     #>str_enter_initials
        sta     ptr1+1
        lda     #10
        ldx     #9
        jsr     draw_string_l0

        ; Row 16: "A-Z: TYPE       ENTER: CONFIRM"
        lda     #<str_initials_help1
        sta     ptr1
        lda     #>str_initials_help1
        sta     ptr1+1
        lda     #5
        ldx     #16
        jsr     draw_string_l0

        ; Row 18: "ARROWS: CYCLE   SPACE: CONFIRM"
        lda     #<str_initials_help2
        sta     ptr1
        lda     #>str_initials_help2
        sta     ptr1+1
        lda     #5
        ldx     #18
        jsr     draw_string_l0
        rts

; ==============================================================================
; initials_screen_update
; Render 3 initials with cursor and poll keyboard/arrows
; ==============================================================================
initials_screen_update:
        inc     title_blink_timer

        ; Render 3 initials with cursor brackets at Row 12
        ; Initial 0: [ Col 17, Letter Col 18, ] Col 19
        ldx     #17
        ldy     #12
        lda     hiscore_char_idx
        cmp     #0
        beq     @brk0
        lda     #' '
        bra     :+
@brk0:  lda     #'['
:       jsr     draw_char_l0

        ldx     #18
        ldy     #12
        lda     player_initials
        jsr     draw_char_l0

        ldx     #19
        ldy     #12
        lda     hiscore_char_idx
        cmp     #0
        beq     @cbrk0
        lda     #' '
        bra     :+
@cbrk0: lda     #']'
:       jsr     draw_char_l0

        ; Initial 1: [ Col 20, Letter Col 21, ] Col 22
        ldx     #20
        ldy     #12
        lda     hiscore_char_idx
        cmp     #1
        beq     @brk1
        lda     #' '
        bra     :+
@brk1:  lda     #'['
:       jsr     draw_char_l0

        ldx     #21
        ldy     #12
        lda     player_initials+1
        jsr     draw_char_l0

        ldx     #22
        ldy     #12
        lda     hiscore_char_idx
        cmp     #1
        beq     @cbrk1
        lda     #' '
        bra     :+
@cbrk1: lda     #']'
:       jsr     draw_char_l0

        ; Initial 2: [ Col 23, Letter Col 24, ] Col 25
        ldx     #23
        ldy     #12
        lda     hiscore_char_idx
        cmp     #2
        beq     @brk2
        lda     #' '
        bra     :+
@brk2:  lda     #'['
:       jsr     draw_char_l0

        ldx     #24
        ldy     #12
        lda     player_initials+2
        jsr     draw_char_l0

        ldx     #25
        ldy     #12
        lda     hiscore_char_idx
        cmp     #2
        beq     @cbrk2
        lda     #' '
        bra     :+
@cbrk2: lda     #']'
:       jsr     draw_char_l0

        ; 1. Check Keyboard Queue via HAL
        jsr     hal_get_key
        bne     :+
        jmp     @check_matrix_initials
:
        ; Pop ASCII char from queue and arm matrix debounce so held key doesn't double-trigger
        sta     scratch_byte
        lda     #15
        sta     key_debounce
        lda     scratch_byte

        ; Lowercase conversion
        cmp     #'a'
        bcc     :+
        cmp     #'z'+1
        bcs     :+
        and     #$DF
        sta     scratch_byte
:
        ; Check A-Z
        lda     scratch_byte
        cmp     #'A'
        bcc     @check_bs
        cmp     #'Z'+1
        bcs     @check_bs

        ; Character typed: set at hiscore_char_idx
        ldx     hiscore_char_idx
        sta     player_initials, x
        sta     hiscore_cursor_char
        inc     hiscore_char_idx
        lda     hiscore_char_idx
        cmp     #3
        bne     :+
        jmp     @commit_entry
:       ldx     hiscore_char_idx
        lda     player_initials, x
        sta     hiscore_cursor_char
        jmp     @kbd_done

@check_bs:
        ; Backspace ($7F or $08)
        cmp     #$7F
        beq     @do_bs
        cmp     #$08
        bne     @check_enter
@do_bs:
        lda     hiscore_char_idx
        bne     :+
        jmp     @kbd_done
:       dec     hiscore_char_idx
        ldx     hiscore_char_idx
        lda     player_initials, x
        sta     hiscore_cursor_char
        jmp     @kbd_done

@check_enter:
        ; Enter ($0D)
        cmp     #$0D
        bne     @check_arrow_chars
        inc     hiscore_char_idx
        lda     hiscore_char_idx
        cmp     #3
        bne     :+
        jmp     @commit_entry
:       ldx     hiscore_char_idx
        lda     player_initials, x
        sta     hiscore_cursor_char
        jmp     @kbd_done

@check_arrow_chars:
        ; Left arrow ($88)
        cmp     #$88
        bne     :+
        jsr     @initial_char_prev
        jmp     @kbd_done
:
        ; Right arrow ($87)
        cmp     #$87
        bne     :+
        jsr     @initial_char_next
        jmp     @kbd_done
:
        ; Space ($20)
        cmp     #' '
        bne     :+
        inc     hiscore_char_idx
        lda     hiscore_char_idx
        cmp     #3
        bne     @spc_advance
        jmp     @commit_entry
@spc_advance:
        ldx     hiscore_char_idx
        lda     player_initials, x
        sta     hiscore_cursor_char
        jmp     @kbd_done
:
        ; ESC ($1B)
        cmp     #$1B
        bne     :+
        jmp     @commit_entry
:       jmp     @kbd_done

@check_matrix_initials:
        ; Check debounce timer
        lda     key_debounce
        beq     :+
        dec     key_debounce
        jmp     @kbd_done
:
        jsr     hal_read_input
        sta     scratch_byte

        ; Left Arrow / Joystick Left
        and     #INPUT_LEFT
        beq     :+
        jsr     @initial_char_prev
        lda     #12
        sta     key_debounce
        jmp     @kbd_done
:
        ; Right Arrow / Joystick Right
        lda     scratch_byte
        and     #INPUT_RIGHT
        beq     :+
        jsr     @initial_char_next
        lda     #12
        sta     key_debounce
        jmp     @kbd_done
:
        ; Space / Fire / Enter
        lda     scratch_byte
        and     #(INPUT_FIRE | INPUT_ENTER)
        beq     @kbd_done
        inc     hiscore_char_idx
        lda     #15
        sta     key_debounce
        lda     hiscore_char_idx
        cmp     #3
        bne     @mspc_advance
        jmp     @commit_entry
@mspc_advance:
        ldx     hiscore_char_idx
        lda     player_initials, x
        sta     hiscore_cursor_char

@kbd_done:
        rts

@initial_char_prev:
        dec     hiscore_cursor_char
        lda     hiscore_cursor_char
        cmp     #'A'
        bcs     :+
        lda     #'Z'
        sta     hiscore_cursor_char
:       ldx     hiscore_char_idx
        sta     player_initials, x
        rts

@initial_char_next:
        inc     hiscore_cursor_char
        lda     hiscore_cursor_char
        cmp     #'Z'+1
        bcc     :+
        lda     #'A'
        sta     hiscore_cursor_char
:       ldx     hiscore_char_idx
        sta     player_initials, x
        rts

@commit_entry:
        lda     hiscore_rank
        jsr     highscore_insert
        jsr     highscore_save
        jmp     game_hiscore_continue

; ==============================================================================
; game_over_init & game_over_update
; ==============================================================================
game_over_init:
        jsr     sfx_stop_ufo
        stz     ufo_active
        jsr     update_ufo_sprite

        lda     #8
        ldx     #16
        jsr     clear_l0_rows

        lda     #<str_game_over
        sta     ptr1
        lda     #>str_game_over
        sta     ptr1+1
        lda     #13
        ldx     #10
        jsr     draw_string_l0

        lda     #<str_game_over_cont
        sta     ptr1
        lda     #>str_game_over_cont
        sta     ptr1+1
        lda     #5
        ldx     #13
        jsr     draw_string_l0

        lda     #40
        sta     key_debounce
        rts

game_over_update:
        lda     key_debounce
        beq     :+
        dec     key_debounce
        rts
:
        jsr     hal_read_input
        and     #(INPUT_FIRE | INPUT_ESC)
        bne     @go_title
        rts

@go_title:
        stz     game_state
        jsr     title_screen_init
        rts

; ==============================================================================
; hud_redraw_gameplay
; Redraw top HUD and bottom lives/credit on Layer 0 during gameplay
; ==============================================================================
hud_redraw_gameplay:
        lda     #<str_score1
        sta     ptr1
        lda     #>str_score1
        sta     ptr1+1
        lda     #2
        ldx     #0
        jsr     draw_string_l0

        lda     #<str_hiscore
        sta     ptr1
        lda     #>str_hiscore
        sta     ptr1+1
        lda     #16
        ldx     #0
        jsr     draw_string_l0

        lda     #<str_score2
        sta     ptr1
        lda     #>str_score2
        sta     ptr1+1
        lda     #30
        ldx     #0
        jsr     draw_string_l0

        jsr     hud_update_score

        lda     num_players
        cmp     #2
        bne     @hud_1p_zeros

        ; In 2-player mode, ensure both SCORE<1> and SCORE<2> are drawn
        lda     p1_score
        sta     tmp1
        lda     p1_score+1
        sta     tmp1+1
        jsr     bin_to_dec_5
        lda     #<dec_buffer
        sta     ptr1
        lda     #>dec_buffer
        sta     ptr1+1
        lda     #4
        ldx     #1
        jsr     draw_string_l0

        lda     p2_score
        sta     tmp1
        lda     p2_score+1
        sta     tmp1+1
        jsr     bin_to_dec_5
        lda     #<dec_buffer
        sta     ptr1
        lda     #>dec_buffer
        sta     ptr1+1
        lda     #32
        ldx     #1
        jsr     draw_string_l0
        bra     @hud_lives

@hud_1p_zeros:
        lda     #<str_zeros
        sta     ptr1
        lda     #>str_zeros
        sta     ptr1+1
        lda     #32
        ldx     #1
        jsr     draw_string_l0

@hud_lives:
        jsr     hud_update_lives
        rts

; ==============================================================================
; hud_update_score
; Syncs player_score into p1_score/p2_score, updates high_score if exceeded,
; and renders active player score and high_score on Layer 0 Row 1.
; ==============================================================================
hud_update_score:
        jsr     game_sync_active_score

        ; Check if player_score > high_score
        lda     player_score+1
        cmp     high_score+1
        bcc     @draw_scores
        bne     @new_high
        lda     player_score
        cmp     high_score
        bcc     @draw_scores
@new_high:
        lda     player_score
        sta     high_score
        lda     player_score+1
        sta     high_score+1

@draw_scores:
.ifndef __TEST__
        lda     player_score
        sta     tmp1
        lda     player_score+1
        sta     tmp1+1
        jsr     bin_to_dec_5
        lda     #<dec_buffer
        sta     ptr1
        lda     #>dec_buffer
        sta     ptr1+1
        lda     active_player
        bne     @score_col_p2
        lda     #4
        bra     @draw_active_score
@score_col_p2:
        lda     #32
@draw_active_score:
        ldx     #1
        jsr     draw_string_l0

        lda     high_score
        sta     tmp1
        lda     high_score+1
        sta     tmp1+1
        jsr     bin_to_dec_5
        lda     #<dec_buffer
        sta     ptr1
        lda     #>dec_buffer
        sta     ptr1+1
        lda     #18
        ldx     #1
        jsr     draw_string_l0
.endif
        rts

; ==============================================================================
; hud_update_lives
; Formats str_lives buffer with current player_lives ('0' + lives) and
; (player_lives - 1) mini-tank glyphs, then draws to Layer 0 Row 24.
; ==============================================================================
hud_update_lives:
        lda     player_lives
        clc
        adc     #'0'
        sta     str_lives
        lda     #' '
        sta     str_lives+1

        ldx     #2
@blank_loop:
        lda     #' '
        sta     str_lives, x
        inx
        cpx     #12
        bne     @blank_loop
        stz     str_lives, x            ; Null-terminate at str_lives+12

        lda     player_lives
        beq     @lives_ready
        dec     A                       ; Reserve count = player_lives - 1
        beq     @lives_ready
        cmp     #5                      ; Max 4 reserve icons
        bcc     :+
        lda     #4
:
        tay                             ; Y = reserve icon count (1..4)
        ldx     #2                      ; X = byte offset in str_lives
@tank_loop:
        lda     #TILE_MINI_TANK
        sta     str_lives, x
        inx
        inx                             ; Space between mini-tanks
        dey
        bne     @tank_loop

@lives_ready:
.ifndef __TEST__
        lda     #<str_lives
        sta     ptr1
        lda     #>str_lives
        sta     ptr1+1
        lda     #1
        ldx     #24
        jsr     draw_string_l0
.endif
        rts

; ==============================================================================
; level_banner_show
; Formats pre-level / turn banner into str_level_banner and draws it centered
; on Row 12 in front of playfield sprites:
;   - 1-player mode: "LEVEL {n}"
;   - 2-player new level (turn_banner_mode == 0): "PLAYER {p} - LEVEL {n}"
;   - 2-player turn resume (turn_banner_mode == 1): "PLAYER {p}"
; ==============================================================================
level_banner_show:
        lda     num_players
        cmp     #2
        beq     @banner_2p

        ; 1-player mode: "LEVEL " + digits
        ldx     #0
@prefix_loop:
        lda     str_level_prefix, x
        sta     str_level_banner, x
        inx
        cpx     #6
        bne     @prefix_loop
        ldy     #6
        bra     @append_level_digits

@banner_2p:
        ; Copy "PLAYER " (7 bytes)
        ldx     #0
@p_prefix_loop:
        lda     str_player_prefix, x
        sta     str_level_banner, x
        inx
        cpx     #7
        bne     @p_prefix_loop

        ; Append '1' or '2'
        lda     active_player
        clc
        adc     #'1'
        sta     str_level_banner + 7

        ; Mid-wave turn resume: "PLAYER {p}" only
        lda     turn_banner_mode
        beq     @banner_2p_level
        ldy     #8
        lda     #0
        sta     str_level_banner, y
        bra     @banner_draw

@banner_2p_level:
        ; Append " - LEVEL " (9 bytes) at offset 8..16
        ldx     #0
        ldy     #8
@dash_level_loop:
        lda     str_dash_level, x
        sta     str_level_banner, y
        inx
        iny
        cpx     #9
        bne     @dash_level_loop
        ; Y = 17, fall through to append level digits

@append_level_digits:
        phy                             ; Save destination offset in str_level_banner
        lda     current_level
        sta     tmp1
        lda     current_level+1
        sta     tmp1+1
        jsr     bin_to_dec_5

        ; Skip up to 4 leading '0' digits in dec_buffer
        ldx     #0
@skip_zeros:
        cpx     #4
        beq     @copy_digits
        lda     dec_buffer, x
        cmp     #'0'
        bne     @copy_digits
        inx
        bra     @skip_zeros

@copy_digits:
        ply                             ; Restore destination offset in str_level_banner
@digit_copy:
        lda     dec_buffer, x
        sta     str_level_banner, y
        iny
        inx
        cpx     #5
        bne     @digit_copy
        lda     #0
        sta     str_level_banner, y     ; Null-terminate; Y = string length

@banner_draw:
.ifndef __TEST__
        phy                             ; Save string length across clear_l0_rows
        lda     #LEVEL_BANNER_ROW
        ldx     #LEVEL_BANNER_ROW
        jsr     clear_l0_rows
        pla
        sta     scratch_byte
        lda     #<str_level_banner
        sta     ptr1
        lda     #>str_level_banner
        sta     ptr1+1
        sec
        lda     #40
        sbc     scratch_byte
        lsr     A                       ; Centered column = (40 - length) / 2
        ldx     #LEVEL_BANNER_ROW
        jsr     draw_string_l0_fg
.endif
        rts

; ==============================================================================
; level_banner_clear
; Clears the pre-level banner buffer and erases Row 12 tiles & attributes.
; ==============================================================================
level_banner_clear:
        stz     str_level_banner
.ifndef __TEST__
        lda     #LEVEL_BANNER_ROW
        ldx     #LEVEL_BANNER_ROW
        jsr     clear_l0_rows
.endif
        rts
