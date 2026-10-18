; ==============================================================================
; src/sound.s - VCSS Audio Driver & Sound Effects Engine for VC83 Invaders
; ==============================================================================
; Provides 100% collision-free audio across 8 hardware voices and 4 timbres:
;   Voices 0-3: Quiet atmospheric C-minor background theme music (Timbre 0)
;   Voice 4:    4-note descending bass Invader March (Timbre 1)
;   Voice 5:    Player Laser launch pitch sweep (Timbre 2, EG2 -> Detune mod)
;   Voice 6:    Mystery UFO continuous warble (Timbre 2, LFO1 -> Detune mod)
;   Voice 7:    Invader & Tank explosions (Timbre 3, filtered LFSR noise + rumble)
;
; Driven synchronously at 60 Hz via sound_tick called from VBLANK.
; ==============================================================================

.export sound_init, sound_tick
.export sfx_play_march, sfx_play_laser
.export sfx_start_ufo, sfx_stop_ufo
.export sfx_play_invader_explosion, sfx_play_tank_explosion
.export sfx_play_ufo_start, sfx_play_ufo_stop
.export sfx_play_invader_hit, sfx_play_player_hit

; ------------------------------------------------------------------------------
; Public Entry: sound_init
; Initializes VCSS master volumes, global LFOs, loads 4 timbres, configures
; voice routing and panning, and resets sound engine sequencer state.
; ------------------------------------------------------------------------------
sound_init:
        ; Ensure VCSS registers are mapped into Window C ($C000-$CFFF)
        lda     #BANK_VCSS
        sta     BANK_SELECT_C

        ; 1. Set Master Stereo Volumes to unity (128 = 1.0)
        lda     #128
        sta     VCSS_MASTER_LEFT
        sta     VCSS_MASTER_RIGHT

        ; 2. Configure Global LFO 1 for Mystery UFO Warble (Triangle, ~6.0 Hz)
        lda     #WAVE_TRIANGLE
        sta     VCSS_LFO1_WAVE
        lda     #$31                    ; Low byte of 2097 ($0831 = 6.0 Hz)
        sta     VCSS_LFO1_RATE_LO
        lda     #$08                    ; High byte
        sta     VCSS_LFO1_RATE_HI

        ; Reset LFO 2
        stz     VCSS_LFO2_WAVE
        stz     VCSS_LFO2_RATE_LO
        stz     VCSS_LFO2_RATE_HI

        ; 3. Load 4 Timbres into VCSS Timbre RAM ($C080-$C0FF, 128 bytes)
        ldx     #0
@load_timbres_loop:
        lda     timbre_preset_data, x
        sta     VCSS_TIMBRE_BASE, x
        inx
        cpx     #(4 * TIMBRE_STRIDE)
        bne     @load_timbres_loop

        ; 4. Silence and Initialize All 8 Voices ($C040-$C07F)
        ldx     #0
@init_voice_loop:
        stz     VCSS_VOICE_BASE + V_PITCH_LO, x
        stz     VCSS_VOICE_BASE + V_PITCH_HI, x
        stz     VCSS_VOICE_BASE + V_STYLE, x
        stz     VCSS_VOICE_BASE + V_VELOCITY, x
        stz     VCSS_VOICE_BASE + V_LEFT_LVL, x
        stz     VCSS_VOICE_BASE + V_RIGHT_LVL, x
        txa
        clc
        adc     #VOICE_STRIDE
        tax
        cpx     #(8 * VOICE_STRIDE)
        bne     @init_voice_loop

        ; 5. Configure Dedicated Voice Parameters & Panning
        ; Voice 0: Music Bass (Timbre 0, Center-low)
        lda     #TIMBRE_MUSIC
        sta     VCSS_VOICE_BASE + (0 * VOICE_STRIDE) + V_STYLE
        lda     #45
        sta     VCSS_VOICE_BASE + (0 * VOICE_STRIDE) + V_LEFT_LVL
        sta     VCSS_VOICE_BASE + (0 * VOICE_STRIDE) + V_RIGHT_LVL

        ; Voice 1: Music Arpeggio (Timbre 0, Pan Left)
        lda     #TIMBRE_MUSIC
        sta     VCSS_VOICE_BASE + (1 * VOICE_STRIDE) + V_STYLE
        lda     #50
        sta     VCSS_VOICE_BASE + (1 * VOICE_STRIDE) + V_LEFT_LVL
        lda     #35
        sta     VCSS_VOICE_BASE + (1 * VOICE_STRIDE) + V_RIGHT_LVL

        ; Voice 2: Music Atmosphere Pad (Timbre 0, Pan Right)
        lda     #TIMBRE_MUSIC
        sta     VCSS_VOICE_BASE + (2 * VOICE_STRIDE) + V_STYLE
        lda     #35
        sta     VCSS_VOICE_BASE + (2 * VOICE_STRIDE) + V_LEFT_LVL
        lda     #50
        sta     VCSS_VOICE_BASE + (2 * VOICE_STRIDE) + V_RIGHT_LVL

        ; Voice 3: Music Accent / Counterpoint (Timbre 0, Center)
        lda     #TIMBRE_MUSIC
        sta     VCSS_VOICE_BASE + (3 * VOICE_STRIDE) + V_STYLE
        lda     #40
        sta     VCSS_VOICE_BASE + (3 * VOICE_STRIDE) + V_LEFT_LVL
        sta     VCSS_VOICE_BASE + (3 * VOICE_STRIDE) + V_RIGHT_LVL

        ; Voice 4: Invader March (Timbre 1, Balanced Bass)
        lda     #TIMBRE_MARCH
        sta     VCSS_VOICE_BASE + (4 * VOICE_STRIDE) + V_STYLE
        lda     #62
        sta     VCSS_VOICE_BASE + (4 * VOICE_STRIDE) + V_LEFT_LVL
        sta     VCSS_VOICE_BASE + (4 * VOICE_STRIDE) + V_RIGHT_LVL

        ; Voice 5: Player Laser Launch (Timbre 2, Balanced Stereo)
        lda     #TIMBRE_SWEEP
        sta     VCSS_VOICE_BASE + (5 * VOICE_STRIDE) + V_STYLE
        lda     #<200
        sta     VCSS_VOICE_BASE + (5 * VOICE_STRIDE) + V_PITCH_LO
        lda     #>200
        sta     VCSS_VOICE_BASE + (5 * VOICE_STRIDE) + V_PITCH_HI
        lda     #64
        sta     VCSS_VOICE_BASE + (5 * VOICE_STRIDE) + V_LEFT_LVL
        sta     VCSS_VOICE_BASE + (5 * VOICE_STRIDE) + V_RIGHT_LVL

        ; Voice 6: Mystery UFO Warble (Shares Timbre 1 when UFO active)
        lda     #TIMBRE_MARCH
        sta     VCSS_VOICE_BASE + (6 * VOICE_STRIDE) + V_STYLE
        lda     #<1350
        sta     VCSS_VOICE_BASE + (6 * VOICE_STRIDE) + V_PITCH_LO
        lda     #>1350
        sta     VCSS_VOICE_BASE + (6 * VOICE_STRIDE) + V_PITCH_HI
        lda     #55
        sta     VCSS_VOICE_BASE + (6 * VOICE_STRIDE) + V_LEFT_LVL
        sta     VCSS_VOICE_BASE + (6 * VOICE_STRIDE) + V_RIGHT_LVL

        ; Voice 7: Explosions (Timbre 3)
        lda     #TIMBRE_EXPLOSION
        sta     VCSS_VOICE_BASE + (7 * VOICE_STRIDE) + V_STYLE
        lda     #<NOTE_C4
        sta     VCSS_VOICE_BASE + (7 * VOICE_STRIDE) + V_PITCH_LO
        lda     #>NOTE_C4
        sta     VCSS_VOICE_BASE + (7 * VOICE_STRIDE) + V_PITCH_HI
        lda     #127
        sta     VCSS_VOICE_BASE + (7 * VOICE_STRIDE) + V_LEFT_LVL
        sta     VCSS_VOICE_BASE + (7 * VOICE_STRIDE) + V_RIGHT_LVL

        ; 6. Reset Audio Engine Variables
        lda     #55
        sta     sound_march_tempo
        sta     sound_march_timer
        stz     sound_march_idx
        stz     sfx_laser_timer
        stz     sfx_explosion_timer
        stz     sfx_ufo_state

        ; Reset Music Sequencer to Start of Score
        lda     #<music_score_data
        sta     music_seq_ptr
        lda     #>music_score_data
        sta     music_seq_ptr+1
        lda     #1
        sta     music_seq_timer
        stz     music_tempo_cnt

        rts

; ------------------------------------------------------------------------------
; Public Entry: sound_tick
; Synchronous 60 Hz Audio Tick (Called once per frame from game VBLANK loop)
; Manages SFX timers, march tempo countdown, and background music sequencer.
; Note: Laser (Timbre 2) and Explosion (Timbre 3) use VCSS hardware Auto-Release
; envelopes so they decay naturally without software gate cutoff.
; ------------------------------------------------------------------------------
sound_tick:
        ; Ensure Window C is mapped to VCSS
        lda     #BANK_VCSS
        sta     BANK_SELECT_C

        ; --- Subsystem 1: Laser SFX Timer ---
        lda     sfx_laser_timer
        beq     @check_explosion
        dec     sfx_laser_timer

@check_explosion:
        ; --- Subsystem 2: Explosion SFX Timer ---
        lda     sfx_explosion_timer
        beq     @check_march
        dec     sfx_explosion_timer

@check_march:
        ; --- Subsystem 3: Dynamic Invader March Tempo Countdown ---
        ; Only march during active gameplay when invaders are alive
        lda     game_state
        cmp     #1
        bne     @check_music
        lda     invaders_alive_cnt
        beq     @check_music

        lda     sound_march_timer
        beq     @march_trigger
        dec     sound_march_timer
        bne     @check_music

@march_trigger:
        jsr     sfx_play_march

        ; Calculate next march interval: max(4, invaders_alive_cnt)
        lda     invaders_alive_cnt
        cmp     #4
        bcs     :+
        lda     #4
:
        sta     sound_march_tempo
        sta     sound_march_timer

@check_music:
        ; --- Subsystem 4: Background Theme Music Sequencer ---
        lda     music_seq_timer
        beq     @fetch_music_events
        dec     music_seq_timer
        rts

@fetch_music_events:
        ; Bound maximum events per frame to prevent potential infinite loop
        lda     #16
        sta     music_tempo_cnt

@event_loop:
        dec     music_tempo_cnt
        beq     @event_done

        ldy     #0
        lda     (music_seq_ptr), y
        cmp     #$FF                    ; $FF = Loop to beginning of score
        bne     @check_delay

        ; Wrap pointer back to start of score
        lda     #<music_score_data
        sta     music_seq_ptr
        lda     #>music_score_data
        sta     music_seq_ptr+1
        jmp     @event_loop

@check_delay:
        cmp     #$FE                    ; $FE = Delay marker: .byte $FE, <delay_frames>
        bne     @process_voice_note

        ; Advance pointer past $FE
        inc     music_seq_ptr
        bne     :+
        inc     music_seq_ptr+1
:
        ldy     #0
        lda     (music_seq_ptr), y      ; Delay count in 60 Hz frames
        sta     music_seq_timer

        ; Advance pointer past delay byte
        inc     music_seq_ptr
        bne     :+
        inc     music_seq_ptr+1
:
        rts                             ; Delay armed, return for this frame

@process_voice_note:
        ; A is Voice index (0..3)
        asl
        asl
        asl
        tax                             ; X = Voice stride offset ($00, $08, $10, $18)

        ; Advance pointer past voice byte
        inc     music_seq_ptr
        bne     :+
        inc     music_seq_ptr+1
:
        ldy     #0
        lda     (music_seq_ptr), y      ; Note index (0 = rest/off, 1..21 = note)
        tay                             ; Y = note index

        ; Advance pointer past note byte
        inc     music_seq_ptr
        bne     :+
        inc     music_seq_ptr+1
:
        cpy     #0
        beq     @silence_music_voice

        ; Set voice pitch from lookup table
        lda     theme_notes_lo, y
        sta     VCSS_VOICE_BASE + V_PITCH_LO, x
        lda     theme_notes_hi, y
        sta     VCSS_VOICE_BASE + V_PITCH_HI, x

        ; Read and trigger velocity
        ldy     #0
        lda     (music_seq_ptr), y
        sta     VCSS_VOICE_BASE + V_VELOCITY, x ; Hardware note trigger

        ; Advance pointer past velocity byte
        inc     music_seq_ptr
        bne     :+
        inc     music_seq_ptr+1
:
        jmp     @event_loop

@silence_music_voice:
        ; Read and skip velocity byte
        stz     VCSS_VOICE_BASE + V_VELOCITY, x ; Silence voice
        inc     music_seq_ptr
        bne     :+
        inc     music_seq_ptr+1
:
        jmp     @event_loop

@event_done:
        rts

; ------------------------------------------------------------------------------
; Public Entry: sfx_play_march
; Plays the next note of the 4-note descending bass invader march on Voice 4.
; Tones: 212 (Eb1), 200 (D1), 189 (Db1), 178 (C1).
; While the UFO is active (sharing Timbre 1), advances index without triggering.
; ------------------------------------------------------------------------------
sfx_play_march:
        lda     #BANK_VCSS
        sta     BANK_SELECT_C

        ldx     sound_march_idx
        lda     sfx_ufo_state
        bne     @advance_only

        lda     march_notes_lo, x
        sta     VCSS_VOICE_BASE + (4 * VOICE_STRIDE) + V_PITCH_LO
        lda     march_notes_hi, x
        sta     VCSS_VOICE_BASE + (4 * VOICE_STRIDE) + V_PITCH_HI

        ; Punchy note trigger (Auto-release envelope on Timbre 1)
        lda     #115
        sta     VCSS_VOICE_BASE + (4 * VOICE_STRIDE) + V_VELOCITY

@advance_only:
        ; Advance march index modulo 4
        inx
        txa
        and     #$03
        sta     sound_march_idx
        rts

; ------------------------------------------------------------------------------
; Public Entry: sfx_play_laser
; Fires player missile launch sound effect on Voice 5 (Timbre 2).
; Single hardware auto-releasing note with Stage-2 Peak filter, noise, ring mod,
; and EG2 sweeping cutoff, drive, and resonance.
; ------------------------------------------------------------------------------
sfx_play_laser:
        lda     #BANK_VCSS
        sta     BANK_SELECT_C

        lda     #<200
        sta     VCSS_VOICE_BASE + (5 * VOICE_STRIDE) + V_PITCH_LO
        lda     #>200
        sta     VCSS_VOICE_BASE + (5 * VOICE_STRIDE) + V_PITCH_HI
        lda     #64
        sta     VCSS_VOICE_BASE + (5 * VOICE_STRIDE) + V_LEFT_LVL
        sta     VCSS_VOICE_BASE + (5 * VOICE_STRIDE) + V_RIGHT_LVL

        ; Trigger note onset (hardware Auto-Release + EG2 sweeps run automatically)
        lda     #120
        sta     VCSS_VOICE_BASE + (5 * VOICE_STRIDE) + V_VELOCITY

        lda     #20
        sta     sfx_laser_timer
        rts

; ------------------------------------------------------------------------------
; Public Entry: sfx_start_ufo / sfx_stop_ufo
; Controls Voice 6 continuous Mystery UFO warble sound effect.
; Swaps Timbre 1 ($C0A0) to the UFO patch while UFO is active, then restores
; the Invader March patch into Timbre 1 when the UFO leaves.
; ------------------------------------------------------------------------------
sfx_start_ufo:
        lda     #BANK_VCSS
        sta     BANK_SELECT_C

        lda     #1
        sta     sfx_ufo_state

        ; Silence Voice 4 (March) and load UFO patch into Timbre 1 ($C0A0)
        stz     VCSS_VOICE_BASE + (4 * VOICE_STRIDE) + V_VELOCITY
        ldx     #0
@load_ufo_timbre:
        lda     timbre_ufo_data, x
        sta     VCSS_TIMBRE_BASE + (1 * TIMBRE_STRIDE), x
        inx
        cpx     #TIMBRE_STRIDE
        bne     @load_ufo_timbre

        lda     #TIMBRE_MARCH
        sta     VCSS_VOICE_BASE + (6 * VOICE_STRIDE) + V_STYLE
        lda     #<1350
        sta     VCSS_VOICE_BASE + (6 * VOICE_STRIDE) + V_PITCH_LO
        lda     #>1350
        sta     VCSS_VOICE_BASE + (6 * VOICE_STRIDE) + V_PITCH_HI
        lda     #55
        sta     VCSS_VOICE_BASE + (6 * VOICE_STRIDE) + V_LEFT_LVL
        sta     VCSS_VOICE_BASE + (6 * VOICE_STRIDE) + V_RIGHT_LVL

        ; Trigger sustained note
        lda     #110
        sta     VCSS_VOICE_BASE + (6 * VOICE_STRIDE) + V_VELOCITY
        rts

sfx_stop_ufo:
        lda     #BANK_VCSS
        sta     BANK_SELECT_C

        stz     sfx_ufo_state
        stz     VCSS_VOICE_BASE + (6 * VOICE_STRIDE) + V_VELOCITY

        ; Restore Invader March patch into Timbre 1 ($C0A0)
        ldx     #0
@restore_march_timbre:
        lda     timbre_march_data, x
        sta     VCSS_TIMBRE_BASE + (1 * TIMBRE_STRIDE), x
        inx
        cpx     #TIMBRE_STRIDE
        bne     @restore_march_timbre
        rts

; Aliases for survey report compatibility
sfx_play_ufo_start = sfx_start_ufo
sfx_play_ufo_stop  = sfx_stop_ufo

; ------------------------------------------------------------------------------
; Public Entry: sfx_play_invader_explosion
; Triggers invader explosion sound on Voice 7 (Timbre 3) at note C4.
; ------------------------------------------------------------------------------
sfx_play_invader_explosion:
        ; Do not interrupt active player tank explosion
        lda     sfx_explosion_timer
        cmp     #12
        bcs     @skip_invader_exp

        lda     #BANK_VCSS
        sta     BANK_SELECT_C

        lda     #<NOTE_C4
        sta     VCSS_VOICE_BASE + (7 * VOICE_STRIDE) + V_PITCH_LO
        lda     #>NOTE_C4
        sta     VCSS_VOICE_BASE + (7 * VOICE_STRIDE) + V_PITCH_HI
        lda     #127
        sta     VCSS_VOICE_BASE + (7 * VOICE_STRIDE) + V_LEFT_LVL
        sta     VCSS_VOICE_BASE + (7 * VOICE_STRIDE) + V_RIGHT_LVL

        lda     #127
        sta     VCSS_VOICE_BASE + (7 * VOICE_STRIDE) + V_VELOCITY

        lda     #8
        sta     sfx_explosion_timer
@skip_invader_exp:
        rts

sfx_play_invader_hit = sfx_play_invader_explosion

; ------------------------------------------------------------------------------
; Public Entry: sfx_play_tank_explosion
; Triggers full-volume pure-noise two-stage blast + rumble on Voice 7 (Timbre 3).
; ------------------------------------------------------------------------------
sfx_play_tank_explosion:
        lda     #BANK_VCSS
        sta     BANK_SELECT_C

        lda     #<40
        sta     VCSS_VOICE_BASE + (7 * VOICE_STRIDE) + V_PITCH_LO
        stz     VCSS_VOICE_BASE + (7 * VOICE_STRIDE) + V_PITCH_HI
        lda     #127
        sta     VCSS_VOICE_BASE + (7 * VOICE_STRIDE) + V_LEFT_LVL
        sta     VCSS_VOICE_BASE + (7 * VOICE_STRIDE) + V_RIGHT_LVL

        lda     #127
        sta     VCSS_VOICE_BASE + (7 * VOICE_STRIDE) + V_VELOCITY

        lda     #70
        sta     sfx_explosion_timer
        rts

sfx_play_player_hit = sfx_play_tank_explosion

; ==============================================================================
; Audio Data Tables & Preset Definitions
; ==============================================================================

; --- 4-Note Descending Bass Invader March Tables (Eb1, D1, Db1, C1) ---
march_notes_lo:
        .byte   212, 200, 189, 178
march_notes_hi:
        .byte   0, 0, 0, 0

; --- Background Theme Music Note Frequency Tables ---
; Indexed 0..21 by sequencer events
theme_notes_lo:
        .byte   0                       ; 0: Rest
        .byte   <NOTE_C2                ; 1: C2  (357)
        .byte   <NOTE_D2                ; 2: D2  (401)
        .byte   <NOTE_DS2               ; 3: Eb2 (425)
        .byte   <NOTE_F2                ; 4: F2  (477)
        .byte   <NOTE_G2                ; 5: G2  (535)
        .byte   <NOTE_GS2               ; 6: Ab2 (567)
        .byte   <NOTE_AS2               ; 7: Bb2 (636)
        .byte   <NOTE_C3                ; 8: C3  (714)
        .byte   <NOTE_D3                ; 9: D3  (802)
        .byte   <NOTE_DS3               ; 10: Eb3 (850)
        .byte   <NOTE_F3                ; 11: F3  (954)
        .byte   <NOTE_G3                ; 12: G3  (1070)
        .byte   <NOTE_GS3               ; 13: Ab3 (1134)
        .byte   <NOTE_AS3               ; 14: Bb3 (1272)
        .byte   <NOTE_C4                ; 15: C4  (1429)
        .byte   <NOTE_D4                ; 16: D4  (1604)
        .byte   <NOTE_DS4               ; 17: Eb4 (1700)
        .byte   <NOTE_F4                ; 18: F4  (1907)
        .byte   <NOTE_G4                ; 19: G4  (2141)
        .byte   <NOTE_AS4               ; 20: Bb4 (2544)
        .byte   <NOTE_C5                ; 21: C5  (2858)

theme_notes_hi:
        .byte   0
        .byte   >NOTE_C2
        .byte   >NOTE_D2
        .byte   >NOTE_DS2
        .byte   >NOTE_F2
        .byte   >NOTE_G2
        .byte   >NOTE_GS2
        .byte   >NOTE_AS2
        .byte   >NOTE_C3
        .byte   >NOTE_D3
        .byte   >NOTE_DS3
        .byte   >NOTE_F3
        .byte   >NOTE_G3
        .byte   >NOTE_GS3
        .byte   >NOTE_AS3
        .byte   >NOTE_C4
        .byte   >NOTE_D4
        .byte   >NOTE_DS4
        .byte   >NOTE_F4
        .byte   >NOTE_G4
        .byte   >NOTE_AS4
        .byte   >NOTE_C5

; --- 4 VCSS Timbre Parameter Presets (128 bytes total: 4 x 32 bytes) ---
timbre_preset_data:
; -----------------------------------------------------------------------------
; Timbre 0: MUSIC_ATMOSPHERE ($C080)
; Dual detuned Triangle + Saw pad with warm Chamberlin low-pass filter
; -----------------------------------------------------------------------------
        .byte   (WAVE_TRIANGLE << 4) | 0    ; +0:  OSC1_CTRL (Wave 1 Tri, Shape 0)
        .byte   220                         ; +1:  OSC1_ATTACK (soft 15ms swell)
        .byte   140                         ; +2:  OSC1_DECAY
        .byte   60                          ; +3:  OSC1_SUSTAIN (Auto-release off, sustain 60)
        .byte   100                         ; +4:  OSC1_RELEASE (~400ms smooth tail)
        .byte   100                         ; +5:  OSC1_LEVEL
        .byte   <109                        ; +6:  OSC2_DETUNE_LO (+4 cents chorus)
        .byte   >109                        ; +7:  OSC2_DETUNE_HI
        .byte   (WAVE_SAW << 4) | 0         ; +8:  OSC2_CTRL (Wave 2 Saw, Shape 0)
        .byte   220                         ; +9:  OSC2_ATTACK
        .byte   140                         ; +10: OSC2_DECAY
        .byte   60                          ; +11: OSC2_SUSTAIN
        .byte   100                         ; +12: OSC2_RELEASE
        .byte   50                          ; +13: OSC2_LEVEL
        .byte   0                           ; +14: FM_DEPTH
        .byte   0                           ; +15: FEEDBACK_DEPTH
        .byte   0                           ; +16: NOISE_LEVEL
        .byte   0                           ; +17: RING_LEVEL
        .byte   0                           ; +18: OPTIONS
        .byte   FILTER_ENABLE | FILTER_STAGE2 | FILTER_LPF ; +19: FILTER_MODE ($C0)
        .byte   150                         ; +20: FILTER_CUTOFF (warm ~3 kHz cutoff)
        .byte   20                          ; +21: FILTER_RES
        .byte   64                          ; +22: FILTER_DRIVE (unity gain 1.0)
        .byte   0                           ; +23: EG2_DEST_MASK
        .byte   0, 0                        ; +24..25: MOD_ROUTE1, MOD_DEPTH1
        .byte   0, 0                        ; +26..27: MOD_ROUTE2, MOD_DEPTH2
        .byte   0, 0                        ; +28..29: MOD_ROUTE3, MOD_DEPTH3
        .byte   0, 0                        ; +30..31: MOD_ROUTE4, MOD_DEPTH4

; -----------------------------------------------------------------------------
; Timbre 1: SFX_MARCH ($C0A0) - Swapped with timbre_ufo_data when UFO active
; Dark menacing dual-oscillator (Saw + detuned Square) bass march
; -----------------------------------------------------------------------------
timbre_march_data:
        .byte   32, 245, 100, 128, 100, 95, 80, 0
        .byte   48, 245, 108, 128, 108, 80, 0, 0
        .byte   0, 0, 0, 192, 78, 120, 90, 0
        .byte   116, 30, 0, 0, 0, 0, 0, 0

; -----------------------------------------------------------------------------
; Timbre 2: SFX_MISSILE_SHOT ($C0C0)
; Overdriven Stage-2 Peak filter sweep + noise + ring mod + EG2 cutoff/drive/res
; -----------------------------------------------------------------------------
        .byte   35, 250, 88, 128, 88, 85, 0, 0
        .byte   48, 250, 90, 128, 90, 35, 0, 25
        .byte   127, 60, 0, 197, 32, 110, 90, 16
        .byte   116, 125, 148, 85, 216, 100, 132, 95

; -----------------------------------------------------------------------------
; Timbre 3: SFX_EXPLOSION ($C0E0)
; Osc 1 saw (ADSR 240,128,64,54 + auto-release), Osc 2 octave +1 (ADSR 255,128,64,128),
; Noise level 40 driven from Osc 2, Ring level 64; all other settings 0.
; -----------------------------------------------------------------------------
        .byte   (WAVE_SAW << 4) | 0         ; +0:  OSC1_CTRL (Saw, shape 0)
        .byte   240                         ; +1:  OSC1_ATTACK
        .byte   128                         ; +2:  OSC1_DECAY
        .byte   $80 | 64                    ; +3:  OSC1_SUSTAIN (Auto-release on, 64)
        .byte   54                          ; +4:  OSC1_RELEASE
        .byte   0                           ; +5:  OSC1_LEVEL
        .byte   0                           ; +6:  OSC2_DETUNE_LO
        .byte   0                           ; +7:  OSC2_DETUNE_HI
        .byte   0                           ; +8:  OSC2_CTRL
        .byte   255                         ; +9:  OSC2_ATTACK
        .byte   128                         ; +10: OSC2_DECAY
        .byte   64                          ; +11: OSC2_SUSTAIN
        .byte   128                         ; +12: OSC2_RELEASE
        .byte   0                           ; +13: OSC2_LEVEL
        .byte   0                           ; +14: FM_DEPTH
        .byte   0                           ; +15: FEEDBACK_DEPTH
        .byte   40                          ; +16: NOISE_LEVEL
        .byte   64                          ; +17: RING_LEVEL
        .byte   (1 << 4) | $08 | $04        ; +18: OPTIONS (Osc 2 octave +1, ring<-noise, noise<-Osc 2)
        .byte   0, 0, 0, 0, 0               ; +19..23: FILTER_MODE..EG2_DEST_MASK
        .byte   0, 0, 0, 0, 0, 0, 0, 0      ; +24..31: MOD_ROUTE1..MOD_DEPTH4

; -----------------------------------------------------------------------------
; Alternate Timbre 1 Patch: SFX_UFO ($C0A0 while UFO is on screen)
; Warm resonant 2-stage LPF Triangle+Sine warble driven by Global LFO 1
; -----------------------------------------------------------------------------
timbre_ufo_data:
        .byte   16, 240, 100, 127, 100, 115, 40, 0
        .byte   0, 240, 100, 127, 100, 80, 0, 0
        .byte   0, 0, 0, 192, 115, 135, 75, 0
        .byte   213, 127, 213, 127, 117, 65, 0, 0


; -----------------------------------------------------------------------------
; Background Theme Music Score (Compact 3-byte Byte Stream)
; Minimalist C-minor space arpeggio (Carpenter / Tangerine Dream style)
; Format:
;   .byte voice_num (0..3), note_idx (0..21), velocity (1..127)
;   .byte $FE, delay_frames (Wait N 60 Hz frames)
;   .byte $FF (Loop back to start of score)
; -----------------------------------------------------------------------------
music_score_data:
        ; --- Bar 1: C Minor ---
        .byte   0, 1, 80                ; Voice 0 (Bass): C2
        .byte   2, 8, 50                ; Voice 2 (Pad): C3
        .byte   1, 8, 70                ; Voice 1 (Arp): C3
        .byte   $FE, 6                  ; Wait 6 frames (~100 ms)

        .byte   1, 10, 65               ; Voice 1 (Arp): Eb3
        .byte   $FE, 6

        .byte   1, 12, 70               ; Voice 1 (Arp): G3
        .byte   $FE, 6

        .byte   1, 14, 65               ; Voice 1 (Arp): Bb3
        .byte   $FE, 6

        .byte   0, 1, 75                ; Voice 0 (Bass): C2
        .byte   1, 15, 75               ; Voice 1 (Arp): C4
        .byte   $FE, 6

        .byte   1, 14, 65               ; Voice 1 (Arp): Bb3
        .byte   $FE, 6

        .byte   1, 12, 70               ; Voice 1 (Arp): G3
        .byte   $FE, 6

        .byte   1, 10, 65               ; Voice 1 (Arp): Eb3
        .byte   $FE, 6

        ; --- Bar 2: Ab Major 7th / F Minor ---
        .byte   0, 6, 80                ; Voice 0 (Bass): Ab2
        .byte   2, 10, 50               ; Voice 2 (Pad): Eb3
        .byte   1, 8, 70                ; Voice 1 (Arp): C3
        .byte   $FE, 6

        .byte   1, 10, 65               ; Voice 1 (Arp): Eb3
        .byte   $FE, 6

        .byte   1, 13, 70               ; Voice 1 (Arp): Ab3
        .byte   $FE, 6

        .byte   1, 15, 65               ; Voice 1 (Arp): C4
        .byte   $FE, 6

        .byte   0, 6, 75                ; Voice 0 (Bass): Ab2
        .byte   1, 17, 75               ; Voice 1 (Arp): Eb4
        .byte   $FE, 6

        .byte   1, 15, 65               ; Voice 1 (Arp): C4
        .byte   $FE, 6

        .byte   1, 13, 70               ; Voice 1 (Arp): Ab3
        .byte   $FE, 6

        .byte   1, 10, 65               ; Voice 1 (Arp): Eb3
        .byte   $FE, 6

        ; --- Bar 3: Bb Dominant ---
        .byte   0, 7, 80                ; Voice 0 (Bass): Bb2
        .byte   2, 11, 50               ; Voice 2 (Pad): F3
        .byte   1, 9, 70                ; Voice 1 (Arp): D3
        .byte   $FE, 6

        .byte   1, 11, 65               ; Voice 1 (Arp): F3
        .byte   $FE, 6

        .byte   1, 14, 70               ; Voice 1 (Arp): Bb3
        .byte   $FE, 6

        .byte   1, 16, 65               ; Voice 1 (Arp): D4
        .byte   $FE, 6

        .byte   0, 7, 75                ; Voice 0 (Bass): Bb2
        .byte   1, 18, 75               ; Voice 1 (Arp): F4
        .byte   $FE, 6

        .byte   1, 16, 65               ; Voice 1 (Arp): D4
        .byte   $FE, 6

        .byte   1, 14, 70               ; Voice 1 (Arp): Bb3
        .byte   $FE, 6

        .byte   1, 11, 65               ; Voice 1 (Arp): F3
        .byte   $FE, 6

        ; --- Bar 4: G Minor / Turnaround ---
        .byte   0, 5, 80                ; Voice 0 (Bass): G2
        .byte   2, 9, 50                ; Voice 2 (Pad): D3
        .byte   1, 9, 70                ; Voice 1 (Arp): D3
        .byte   $FE, 6

        .byte   1, 12, 65               ; Voice 1 (Arp): G3
        .byte   $FE, 6

        .byte   1, 14, 70               ; Voice 1 (Arp): Bb3
        .byte   $FE, 6

        .byte   1, 16, 65               ; Voice 1 (Arp): D4
        .byte   $FE, 6

        .byte   0, 5, 75                ; Voice 0 (Bass): G2
        .byte   1, 19, 75               ; Voice 1 (Arp): G4
        .byte   $FE, 6

        .byte   1, 16, 65               ; Voice 1 (Arp): D4
        .byte   $FE, 6

        .byte   1, 14, 70               ; Voice 1 (Arp): Bb3
        .byte   $FE, 6

        .byte   1, 12, 65               ; Voice 1 (Arp): G3
        .byte   $FE, 6

        ; End of 4-bar loop: Repeat
        .byte   $FF
