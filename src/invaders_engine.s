; ==============================================================================
; src/invaders_engine.s - Fleet Formation & Authentic One-by-One Stepping
; ==============================================================================

.export invaders_init, invaders_step_one, invaders_check_low, invaders_kill
.export graphics_init_invaders, invaders_redraw_all, invader_type_table

; 55-slot Invader Type Map (11 cols x 5 rows: Row 0=Squid, Rows 1-2=Crab, Rows 3-4=Octopus)
invader_type_table:
        .byte   0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0     ; Row 0: Squid (30 pts)
        .byte   1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1     ; Row 1: Crab (20 pts)
        .byte   1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1     ; Row 2: Crab (20 pts)
        .byte   2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2     ; Row 3: Octopus (10 pts)
        .byte   2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2     ; Row 4: Octopus (10 pts)

; ==============================================================================
; graphics_init_invaders - Initialize 55 Invader Positions and Blit Formation
; ==============================================================================
graphics_init_invaders:
.ifndef __TEST__
        jsr     graphics_clear_layer2
.endif
        ldx     #0                      ; Invader index (0..54)
        lda     invader_origin_y        ; Starting Row Y (dynamic)
        sta     tmp2                    ; Current Row Y
        lda     #0                      ; Row counter (0..4)
        sta     loop_cnt

@row_loop:
        ldy     #0                      ; Column counter (0..10)
        lda     #74                     ; Starting Col X (centers 172px fleet on 320px screen)
        sta     tmp1                    ; Current Col X

@col_loop:
        lda     tmp1
        sta     invader_pos_x, x
        stz     invader_pos_x_hi, x
        lda     tmp2
        sta     invader_pos_y, x

.ifndef __TEST__
        ; Blit this invader: A = index, X = frame 0, Y = draw (0)
        phx
        phy
        txa                             ; A = invader index (0..54)
        ldx     #0                      ; Frame 0
        ldy     #0                      ; Draw (0)
        jsr     blit_invader
        ply
        plx
.endif

        ; Next column: X += 16
        clc
        lda     tmp1
        adc     #16
        sta     tmp1

        inx                             ; Next invader index
        iny
        cpy     #11
        bne     @col_loop

        ; Next row: Y += 16
        clc
        lda     tmp2
        adc     #16
        sta     tmp2

        inc     loop_cnt
        lda     loop_cnt
        cmp     #5
        bne     @row_loop

        rts

; Initialize formation and grid states
invaders_init:
        lda     #INVADERS_TOTAL
        sta     invaders_alive_cnt
        lda     #(INVADERS_TOTAL - 1)   ; Start at bottom row (54 down to 0)
        sta     invader_cursor
        stz     invader_dir
        stz     invader_edge_hit
        stz     invader_anim_frame
        stz     invader_drop_request
        stz     invader_step_timer
        stz     invader_exp_timer
        stz     invader_exp_idx

        ; Mark all 55 invaders alive in grid and clear X high byte
        ldx     #0
        lda     #1
@grid_loop:
        sta     invader_alive_grid, x
        stz     invader_pos_x_hi, x
        inx
        cpx     #INVADERS_TOTAL
        bne     @grid_loop

        rts

; Advance 1 Living Invader per Frame
invaders_step_one:
.ifndef __TEST__
        ; Update active invader explosion animation (3 frames across 9 ticks)
        lda     invader_exp_timer
        beq     @exp_done
        dec     invader_exp_timer
        bne     @check_exp_stage

        ; Timer reached 0: erase explosion from Layer 2
        lda     invader_exp_idx
        ldx     #0
        ldy     #1
        jsr     blit_invader
        bra     @exp_done

@check_exp_stage:
        cmp     #6
        bne     :+
        lda     invader_exp_idx
        ldx     #3                      ; Explosion Frame 1 (expanding starburst)
        ldy     #0
        jsr     blit_invader
        bra     @exp_done
:       cmp     #3
        bne     @exp_done
        lda     invader_exp_idx
        ldx     #4                      ; Explosion Frame 2 (outer embers)
        ldy     #0
        jsr     blit_invader
@exp_done:
.endif
        lda     invaders_alive_cnt
        bne     :+
        rts
:
        ; Scan from invader_cursor down to 0 for next alive invader
        ldx     invader_cursor

@scan_loop:
        cpx     #INVADERS_TOTAL
        bcc     @check_alive

        ; Wrapped below 0 (index < 0 / wrapped to $FF)
        lda     #(INVADERS_TOTAL - 1)
        sta     invader_cursor
        tax
        jsr     invaders_handle_wrap

@check_alive:
        lda     invader_alive_grid, x
        bne     @found_alive
        dex
        jmp     @scan_loop

@found_alive:
        ; X = index of alive invader to step
        ; 1. Erase invader at current position before updating coordinates
.ifndef __TEST__
        phx
        txa                             ; A = index
        ldx     invader_anim_frame      ; Current pass animation frame
        ldy     #1                      ; Erase flag = 1
        jsr     blit_invader
        plx
.endif

        ; 2. If drop_request != 0, drop this single invader by 8px (rippling drop)
        lda     invader_drop_request
        beq     @no_drop
        clc
        lda     invader_pos_y, x
        adc     #INVADER_DROP_PX
        sta     invader_pos_y, x
@no_drop:

        ; 3. Step 16-bit X position based on invader_dir
        lda     invader_dir
        bne     @move_left

@move_right:
        clc
        lda     invader_pos_x, x
        adc     #INVADER_STEP_PX
        sta     invader_pos_x, x
        bcc     :+
        inc     invader_pos_x_hi, x
:       lda     invader_pos_x_hi, x
        cmp     #>INVADER_MAX_X
        bcc     @move_done
        bne     @hit_right
        lda     invader_pos_x, x
        cmp     #<INVADER_MAX_X
        bcc     @move_done
@hit_right:
        lda     #1
        sta     invader_edge_hit
        bra     @move_done

@move_left:
        sec
        lda     invader_pos_x, x
        sbc     #INVADER_STEP_PX
        sta     invader_pos_x, x
        bcs     :+
        dec     invader_pos_x_hi, x
:       lda     invader_pos_x_hi, x
        bne     @move_done
        lda     invader_pos_x, x
        cmp     #(INVADER_MIN_X + 1)
        bcs     @move_done
        lda     #1
        sta     invader_edge_hit

@move_done:
        ; 4. Blit at updated position using current pass animation frame
.ifndef __TEST__
        phx
        txa                             ; A = index
        ldx     invader_anim_frame      ; Current pass animation frame
        ldy     #0                      ; Draw flag = 0
        jsr     blit_invader
        plx
.endif

        ; 5. Decrement cursor to next invader
        dex
        stx     invader_cursor
        cpx     #INVADERS_TOTAL
        bcc     @step_done

        ; Wrapped below 0 ($FF) at end of reverse fleet pass
        lda     #(INVADERS_TOTAL - 1)
        sta     invader_cursor
        jsr     invaders_handle_wrap

@step_done:
        rts

; Subroutine: Handle end-of-pass wrapping, per-pass animation, and drop requests
invaders_handle_wrap:
        ; 1. Toggle animation frame (0 <-> 1) once per fleet pass
        lda     invader_anim_frame
        eor     #1
        sta     invader_anim_frame

        ; 2. Check if any invader touched the edge during the completed pass
        lda     invader_edge_hit
        beq     @no_edge_drop

        ; Edge hit != 0: reverse direction and request ripple drop for next pass
        lda     invader_dir
        eor     #1
        sta     invader_dir

        lda     #1
        sta     invader_drop_request
        stz     invader_edge_hit

        clc
        lda     invader_origin_y
        adc     #INVADER_DROP_PX
        sta     invader_origin_y
        bcc     :+
        inc     invader_origin_y+1
:       rts

@no_edge_drop:
        stz     invader_drop_request    ; No edge hit: clear drop request
        rts

; Check if lowest alive invader reached bunker or tank level
; Returns: A = 0 (safe), 1 (invaded shields), 2 (invaded tank -> Game Over)
invaders_check_low:
        ; Find lowest living invader scanning from bottom (54 down to 0)
        ldx     #(INVADERS_TOTAL - 1)
@find_lowest:
        lda     invader_alive_grid, x
        bne     @found_lowest
        dex
        bpl     @find_lowest

        ; No living invaders
        lda     #0
        rts

@found_lowest:
        ; X contains index of lowest living invader (0..54)
        lda     invader_pos_y, x
        ; Compare against TANK_LOGICAL_Y (184) and SHIELD_TOP_Y (144)
        cmp     #TANK_LOGICAL_Y
        bcs     @tank
        cmp     #SHIELD_TOP_Y
        bcs     @shield
        lda     #0
        rts

@shield:
        lda     #1
        rts

@tank:
        lda     #2
        rts

; Kill invader at index A (0..54)
invaders_kill:
        tax
        cpx     #INVADERS_TOTAL
        bcs     @done

        lda     invader_alive_grid, x
        beq     @done                   ; Already dead

        lda     #0
        sta     invader_alive_grid, x
        dec     invaders_alive_cnt

        ; Start 3-frame explosion animation on Layer 2
.ifndef __TEST__
        phx
        lda     invader_exp_timer
        beq     @start_new_exp
        ; Erase previous exploding invader if still active
        lda     invader_exp_idx
        ldx     #0
        ldy     #1
        jsr     blit_invader
@start_new_exp:
        plx
        stx     invader_exp_idx
        lda     #9
        sta     invader_exp_timer
        phx
        txa
        ldx     #2                      ; Explosion Frame 0 (bright core flash)
        ldy     #0                      ; Draw flag = 0
        jsr     blit_invader
        plx
.endif

        ; Sound effect
        jsr     sfx_play_invader_explosion

        ; Update march tempo: max(4, alive_cnt)
        lda     invaders_alive_cnt
        cmp     #4
        bcs     :+
        lda     #4
:
        sta     sound_march_tempo

@done:
        rts

; ==============================================================================
; invaders_redraw_all - Clear Layer 2 and re-blit all living invaders
; Used after swapping player state on 2-player turn transitions.
; ==============================================================================
invaders_redraw_all:
.ifndef __TEST__
        jsr     graphics_clear_layer2
        ldx     #0
@redraw_loop:
        lda     invader_alive_grid, x
        beq     @redraw_next
        phx
        txa                             ; A = invader index (0..54)
        ldx     invader_anim_frame      ; X = current animation frame (0..1)
        ldy     #0                      ; Y = draw (0)
        jsr     blit_invader
        plx
@redraw_next:
        inx
        cpx     #INVADERS_TOTAL
        bne     @redraw_loop
.endif
        rts
