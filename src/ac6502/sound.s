; ==============================================================================
; ac6502/sound.s - AC6502 3-Voice SID Audio Driver ($9800)
; ==============================================================================
; Maps Space Invaders audio onto the 3 hardware voices of the MOS 6581/8580 SID:
;   Voice 1 ($9800): 4-note descending bass Invader March (Sawtooth)
;   Voice 2 ($9807): Player Laser pitch sweep (Pulse) & Mystery UFO warble (Triangle)
;   Voice 3 ($980E): Invader & Player Tank explosions (LFSR Noise)
;
; Guarded by HW_PRESENT & HW_SID so systems without a SID card run silently.
; ==============================================================================

.export sound_init, sound_tick
.export sfx_play_march, sfx_play_laser
.export sfx_start_ufo, sfx_stop_ufo
.export sfx_play_invader_explosion, sfx_play_tank_explosion
.export sfx_play_ufo_start, sfx_play_ufo_stop
.export sfx_play_invader_hit, sfx_play_player_hit

.segment "RODATA"

; 4-Note Descending Bass Invader March (Eb2, D2, Db2, C2 at 1 MHz SID clock)
sid_march_lo:
        .byte   <$0519, <$04D0, <$048B, <$0449
sid_march_hi:
        .byte   >$0519, >$04D0, >$048B, >$0449

; UFO warble triangle pitch table (8 steps)
sid_ufo_hi:
        .byte   $18, $1B, $1E, $21, $24, $21, $1E, $1B

.segment "CODE"

; ==============================================================================
; sound_init - Initialize SID registers and reset audio engine state
; ==============================================================================
sound_init:
        ; Reset shared audio engine state variables
        lda     #55
        sta     sound_march_tempo
        sta     sound_march_timer
        stz     sound_march_idx
        stz     sfx_laser_timer
        stz     sfx_explosion_timer
        stz     sfx_ufo_state
        stz     music_seq_timer
        stz     music_tempo_cnt

        lda     HW_PRESENT
        and     #HW_SID
        beq     @done

        ; Clear all SID registers $9800..$9817
        ldx     #$17
@clr:
        stz     SID_BASE, x
        dex
        bpl     @clr

        ; Set 50% pulse width ($0800) on Voices 1 & 2
        lda     #$08
        sta     SID_V1_PW_HI
        sta     SID_V2_PW_HI

        ; Master volume = 15 (max)
        lda     #$0F
        sta     SID_MODE_VOL
@done:
        rts

; ==============================================================================
; sound_tick - Synchronous 60 Hz Audio Update
; ==============================================================================
sound_tick:
        ; 1. Update Laser / UFO on Voice 2
        lda     sfx_ufo_state
        beq     @check_laser

        ; UFO warble active on Voice 2: modulate frequency using game_frame_cnt
        lda     sfx_laser_timer
        beq     :+
        dec     sfx_laser_timer
:
        lda     HW_PRESENT
        and     #HW_SID
        beq     @check_explosion

        lda     game_frame_cnt
        lsr
        and     #$07
        tax
        lda     sid_ufo_hi, x
        sta     SID_V2_FREQ_HI
        stz     SID_V2_FREQ_LO
        bra     @check_explosion

@check_laser:
        lda     sfx_laser_timer
        beq     @check_explosion
        dec     sfx_laser_timer
        bne     @sweep_laser

        ; Laser finished: gate off Voice 2
        lda     HW_PRESENT
        and     #HW_SID
        beq     @check_explosion
        lda     #SID_CTRL_PULSE
        sta     SID_V2_CTRL
        bra     @check_explosion

@sweep_laser:
        lda     HW_PRESENT
        and     #HW_SID
        beq     @check_explosion
        ; Downward frequency sweep: freq_hi = $10 + sfx_laser_timer * 2
        lda     sfx_laser_timer
        asl
        clc
        adc     #$10
        sta     SID_V2_FREQ_HI

@check_explosion:
        ; 2. Update Explosion timer on Voice 3
        lda     sfx_explosion_timer
        beq     @check_march
        dec     sfx_explosion_timer
        bne     @check_march

        ; Gate off Voice 3 so release tail finishes
        lda     HW_PRESENT
        and     #HW_SID
        beq     @check_march
        lda     #SID_CTRL_NOISE
        sta     SID_V3_CTRL

@check_march:
        ; 3. Dynamic Invader March Tempo Countdown (Active Gameplay only)
        lda     game_state
        cmp     #1
        bne     @done
        lda     invaders_alive_cnt
        beq     @done

        lda     sound_march_timer
        beq     @march_trigger
        dec     sound_march_timer
        bne     @done

@march_trigger:
        jsr     sfx_play_march

        ; Next march interval = max(4, invaders_alive_cnt)
        lda     invaders_alive_cnt
        cmp     #4
        bcs     :+
        lda     #4
:
        sta     sound_march_tempo
        sta     sound_march_timer
@done:
        rts

; ==============================================================================
; sfx_play_march - Play next note of 4-note descending bass march on Voice 1
; ==============================================================================
sfx_play_march:
        ldx     sound_march_idx

        lda     HW_PRESENT
        and     #HW_SID
        beq     @advance

        ; Hard restart Voice 1 envelope
        stz     SID_V1_CTRL
        stz     SID_V1_AD
        stz     SID_V1_SR

        lda     sid_march_lo, x
        sta     SID_V1_FREQ_LO
        lda     sid_march_hi, x
        sta     SID_V1_FREQ_HI

        lda     #$08                    ; Attack=0, Decay=8
        sta     SID_V1_AD
        lda     #$04                    ; Sustain=0, Release=4
        sta     SID_V1_SR
        lda     #(SID_CTRL_SAWTOOTH | SID_CTRL_GATE)
        sta     SID_V1_CTRL

@advance:
        inx
        txa
        and     #$03
        sta     sound_march_idx
        rts

; ==============================================================================
; sfx_play_laser - Trigger player laser shot on Voice 2
; ==============================================================================
sfx_play_laser:
        lda     #20
        sta     sfx_laser_timer

        ; Do not override continuous UFO warble on Voice 2
        lda     sfx_ufo_state
        bne     @done

        lda     HW_PRESENT
        and     #HW_SID
        beq     @done

        stz     SID_V2_CTRL
        stz     SID_V2_AD
        stz     SID_V2_SR

        stz     SID_V2_FREQ_LO
        lda     #$38
        sta     SID_V2_FREQ_HI
        lda     #$09                    ; Attack=0, Decay=9
        sta     SID_V2_AD
        lda     #$84                    ; Sustain=8, Release=4
        sta     SID_V2_SR
        lda     #(SID_CTRL_PULSE | SID_CTRL_GATE)
        sta     SID_V2_CTRL
@done:
        rts

; ==============================================================================
; sfx_start_ufo / sfx_stop_ufo - Control Mystery UFO warble on Voice 2
; ==============================================================================
sfx_start_ufo:
        lda     #1
        sta     sfx_ufo_state

        lda     HW_PRESENT
        and     #HW_SID
        beq     @done

        stz     SID_V2_CTRL
        stz     SID_V2_FREQ_LO
        lda     #$1E
        sta     SID_V2_FREQ_HI
        lda     #$00
        sta     SID_V2_AD
        lda     #$F4
        sta     SID_V2_SR
        lda     #(SID_CTRL_TRIANGLE | SID_CTRL_GATE)
        sta     SID_V2_CTRL
@done:
        rts

sfx_stop_ufo:
        stz     sfx_ufo_state

        lda     HW_PRESENT
        and     #HW_SID
        beq     @done

        lda     #SID_CTRL_TRIANGLE
        sta     SID_V2_CTRL
@done:
        rts

sfx_play_ufo_start = sfx_start_ufo
sfx_play_ufo_stop  = sfx_stop_ufo

; ==============================================================================
; sfx_play_invader_explosion - Trigger invader explosion noise burst on Voice 3
; ==============================================================================
sfx_play_invader_explosion:
        ; Do not interrupt active player tank explosion
        lda     sfx_explosion_timer
        cmp     #12
        bcs     @done

        lda     #8
        sta     sfx_explosion_timer

        lda     HW_PRESENT
        and     #HW_SID
        beq     @done

        stz     SID_V3_CTRL
        stz     SID_V3_AD
        stz     SID_V3_SR

        stz     SID_V3_FREQ_LO
        lda     #$0C
        sta     SID_V3_FREQ_HI
        lda     #$08                    ; Attack=0, Decay=8
        sta     SID_V3_AD
        lda     #$26                    ; Sustain=2, Release=6
        sta     SID_V3_SR
        lda     #(SID_CTRL_NOISE | SID_CTRL_GATE)
        sta     SID_V3_CTRL
@done:
        rts

sfx_play_invader_hit = sfx_play_invader_explosion

; ==============================================================================
; sfx_play_tank_explosion - Trigger deep noise rumble explosion on Voice 3
; ==============================================================================
sfx_play_tank_explosion:
        lda     #70
        sta     sfx_explosion_timer

        lda     HW_PRESENT
        and     #HW_SID
        beq     @done

        stz     SID_V3_CTRL
        stz     SID_V3_AD
        stz     SID_V3_SR

        stz     SID_V3_FREQ_LO
        lda     #$05
        sta     SID_V3_FREQ_HI
        lda     #$0C                    ; Attack=0, Decay=12
        sta     SID_V3_AD
        lda     #$6A                    ; Sustain=6, Release=10
        sta     SID_V3_SR
        lda     #(SID_CTRL_NOISE | SID_CTRL_GATE)
        sta     SID_V3_CTRL
@done:
        rts

sfx_play_player_hit = sfx_play_tank_explosion
