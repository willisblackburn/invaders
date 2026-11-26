; ==============================================================================
; src/vcss.inc - VC83 Sound Synthesizer (VCSS) Hardware Equates
; Mapped into CPU Window C ($C000-$CFFF) when BANK_SELECT_C = $C0
; ==============================================================================

VCSS_BASE           = $C000

; --- Global Registers ($C000-$C00D) ---
VCSS_MASTER_LEFT    = VCSS_BASE + $00   ; Master left volume (0-71 DUF4.3+8 (+1), 63 = unity)
VCSS_MASTER_RIGHT   = VCSS_BASE + $01   ; Master right volume (0-71 DUF4.3+8 (+1), 63 = unity)
VCSS_INT_ENABLE     = VCSS_BASE + $02   ; Oscillator phase interrupt enable
VCSS_INT_STATUS     = VCSS_BASE + $03   ; Interrupt status flags
VCSS_MOD_CTRL1      = VCSS_BASE + $04   ; Software CV 1 (Mod source 12)
VCSS_MOD_CTRL2      = VCSS_BASE + $05   ; Software CV 2 (Mod source 13)
VCSS_MOD_CTRL3      = VCSS_BASE + $06   ; Software CV 3 (Mod source 14)
VCSS_MOD_CTRL4      = VCSS_BASE + $07   ; Software CV 4 (Mod source 15)
VCSS_LFO1_WAVE      = VCSS_BASE + $08   ; 0=Sine, 1=Tri, 2=Saw, 3=Square
VCSS_LFO1_RATE_LO   = VCSS_BASE + $09   ; LFO 1 rate low byte
VCSS_LFO1_RATE_HI   = VCSS_BASE + $0A   ; LFO 1 rate high byte
VCSS_LFO2_WAVE      = VCSS_BASE + $0B   ; LFO 2 wave
VCSS_LFO2_RATE_LO   = VCSS_BASE + $0C   ; LFO 2 rate low byte
VCSS_LFO2_RATE_HI   = VCSS_BASE + $0D   ; LFO 2 rate high byte

; --- Voice Registers ($C040 + N * 8, N = 0..7) ---
VCSS_VOICE_BASE     = VCSS_BASE + $40
VOICE_STRIDE        = 8

V_PITCH_LO          = 0         ; Phase increment low byte (little-endian)
V_PITCH_HI          = 1         ; Phase increment high byte
V_STYLE             = 2         ; Bits 1:0 = Timbre, Bits 7:2 = Portamento
V_VELOCITY          = 3         ; Bit 7 = Legato, Bits 6:0 = Velocity (TRIGGER)
V_LEFT_LVL          = 4         ; Left channel mix level (0-71 DUF4.3+8 (+1), 63 = unity)
V_RIGHT_LVL         = 5         ; Right channel mix level (0-71 DUF4.3+8 (+1), 63 = unity)
V_LEFT_LEVEL        = V_LEFT_LVL
V_RIGHT_LEVEL       = V_RIGHT_LVL
V_MOD               = 7         ; Per-voice signed modulation controller (-128..+127, Mod source 11)

V_VEL_LEGATO        = $80       ; Bit 7 of V_VELOCITY: commit staged pitch without restarting envelopes

; --- Timbre Registers ($C080 + M * 32, M = 0..3) ---
VCSS_TIMBRE_BASE    = VCSS_BASE + $80
TIMBRE_STRIDE       = 32

T_OSC1_CTRL         = 0         ; Bits 7:4 = Wave, Bits 3:0 = Shape
T_OSC1_ATTACK       = 1         ; EG1 Attack rate (0-63 UF4.2)
T_OSC1_DECAY        = 2         ; EG1 Decay rate (0-63 UF4.2)
T_OSC1_SUSTAIN      = 3         ; Bit 7 = Auto-Release, Bits 5:0 = Sustain level (0-63, 63 = unity)
T_OSC1_RELEASE      = 4         ; EG1 Release rate (0-63 UF4.2)
T_OSC1_LEVEL        = 5         ; Bit 7 = One-Shot, Bits 5:0 = Osc 1 volume (0-63, 63 = unity)
T_OSC2_DETUNE_LO    = 6         ; Osc 2 signed detune low byte (Q1.15)
T_OSC2_DETUNE_HI    = 7         ; Osc 2 signed detune high byte
T_OSC2_CTRL         = 8         ; Osc 2 Wave and Shape
T_OSC2_ATTACK       = 9         ; Osc 2 EG Attack (0-63 UF4.2)
T_OSC2_DECAY        = 10        ; Osc 2 EG Decay (0-63 UF4.2)
T_OSC2_SUSTAIN      = 11        ; Bit 7 = Auto-Release, Bits 5:0 = Osc 2 EG Sustain (0-63, 63 = unity)
T_OSC2_RELEASE      = 12        ; Osc 2 EG Release (0-63 UF4.2)
T_OSC2_LEVEL        = 13        ; Bit 7 = One-Shot, Bits 5:0 = Osc 2 volume (0-63, 63 = unity)
T_FM_DEPTH          = 14        ; FM depth (0-255 DUF4.5+6)
T_FEEDBACK_DEPTH    = 15        ; Osc 2 self feedback depth (0-255 DUF4.5+7)
T_NOISE_LEVEL       = 16        ; 17-bit LFSR noise volume (0-63 DUF4.3+8 (+1), 63 = unity)
T_RING_LEVEL        = 17        ; Ring modulator volume (0-63 DUF4.3+8 (+1), 63 = unity)
T_OPTIONS           = 18        ; Bit 0: Sync, Bit 1: EG2 Cyc, Bit 2: Noise<-Osc2, Bit 3: Ring<-Noise, Bits 7:4: Octave
T_FILTER_MODE       = 19        ; Bit 7: En, Bit 6: Stage 2, Bits 2:0: Type (0=LPF)
T_FILTER_CUTOFF     = 20        ; Chamberlin cutoff frequency (0-237)
T_FILTER_RES        = 21        ; Filter resonance damping (0-255)
T_FILTER_DRIVE      = 22        ; Gain & wavefolder drive (0-95 DUF4.3+8 (+1), 63 = unity, 95 = 16.0X)
T_EG2_DEST_MASK     = 23        ; Dedicated direct EG2 routing mask
T_MOD_ROUTE1        = 24        ; Matrix Slot 1: Bits 7:4 Dest, Bits 3:0 Src
T_MOD_DEPTH1        = 25        ; Matrix Slot 1 signed depth (-128..+127)
T_MOD_ROUTE2        = 26
T_MOD_DEPTH2        = 27
T_MOD_ROUTE3        = 28
T_MOD_DEPTH3        = 29
T_MOD_ROUTE4        = 30
T_MOD_DEPTH4        = 31

; --- Logarithmic Gain (DUF4.3+8 (+1)) & Timbre Flag Constants ---
VCSS_LEVEL_UNITY    = 63        ; 1.0X unity across timbre, mixer, and filter drive
VCSS_MIXER_MAX      = 71        ; 2.0X (+6 dB) ceiling on master and voice mixer registers
VCSS_DRIVE_MAX      = 95        ; 16.0X (+24 dB) ceiling on filter drive

T_SUSTAIN_AUTO_REL  = $80       ; Auto-release on T_OSC1_SUSTAIN / T_OSC2_SUSTAIN
T_LEVEL_SYNC        = $00       ; Sync playback mode (bits 7:6 = 00) on T_OSC1_LEVEL / T_OSC2_LEVEL
T_LEVEL_ONE_SHOT    = $40       ; One-shot playback mode (bits 7:6 = 01) on T_OSC1_LEVEL / T_OSC2_LEVEL
T_LEVEL_RANDOM      = $80       ; Random phase mode (bits 7:6 = 10) on T_OSC1_LEVEL / T_OSC2_LEVEL
T_LEVEL_FREE_RUN    = $C0       ; Free-run playback mode (bits 7:6 = 11) on T_OSC1_LEVEL / T_OSC2_LEVEL
EG2_DST_NOISE       = $10       ; Direct EG2 -> Noise Level modulation bit in T_EG2_DEST_MASK

; --- Waveform & Filter Constants ---
WAVE_SINE           = 0
WAVE_TRIANGLE       = 1
WAVE_SAW            = 2
WAVE_SQUARE         = 3

FILTER_LPF          = 0
FILTER_HPF          = 1
FILTER_BPF          = 2
FILTER_NOTCH        = 3
FILTER_ALLPASS      = 4
FILTER_PEAK         = 5
FILTER_STAGE1       = $00
FILTER_STAGE2       = $40
FILTER_ENABLE       = $80

; --- Modulation Matrix Route Constants (Q2.15 Potentiometer Model) ---
MOD_SRC_NONE        = 0
MOD_SRC_PITCH       = 1
MOD_SRC_VELOCITY    = 2
MOD_SRC_VEL_INV     = 3
MOD_SRC_RANDOM      = 4
MOD_SRC_EG1         = 5
MOD_SRC_EG2         = 6
MOD_SRC_LFO1        = 7
MOD_SRC_LFO2        = 8
MOD_SRC_OSC2        = 9
MOD_SRC_NOISE       = 10
MOD_SRC_VOICE_MOD   = 11
MOD_SRC_MOD_CTRL1   = 12
MOD_SRC_MOD_CTRL2   = 13
MOD_SRC_MOD_CTRL3   = 14
MOD_SRC_MOD_CTRL4   = 15

MOD_DST_NONE        = 0
MOD_DST_VOICE_LVL   = 1
MOD_DST_OSC1_LVL    = 2
MOD_DST_OSC2_LVL    = 3
MOD_DST_OSC1_SHAPE  = 4
MOD_DST_OSC2_SHAPE  = 5
MOD_DST_FM_DEPTH    = 6
MOD_DST_FB_DEPTH    = 7
MOD_DST_CUTOFF      = 8
MOD_DST_RES         = 9
MOD_DST_DRIVE       = 10
MOD_DST_MOD_DEPTH2  = 11
MOD_DST_MOD_DEPTH4  = 12
MOD_DST_PITCH       = 13
MOD_DST_DETUNE1     = 14
MOD_DST_DETUNE2     = 15

; --- Timbre Identifiers ---
TIMBRE_MUSIC        = 0
TIMBRE_MARCH        = 1
TIMBRE_SWEEP        = 2
TIMBRE_EXPLOSION    = 3

; --- Pre-Calculated Note Pitch Equates (192 kHz rate: f * 5.461333) ---
NOTE_G1             = 267       ; $010B (March tone 4)
NOTE_GS1            = 283       ; $011B (March tone 3)
NOTE_A1             = 300       ; $012C (March tone 2)
NOTE_AS1            = 318       ; $013E (March tone 1)
NOTE_B1             = 337       ; $0151
NOTE_C2             = 357       ; $0165
NOTE_CS2            = 378       ; $017A
NOTE_D2             = 401       ; $0191 (Invader explosion)
NOTE_DS2            = 425       ; $01A9
NOTE_E2             = 450       ; $01C2
NOTE_F2             = 477       ; $01DD
NOTE_FS2            = 505       ; $01F9
NOTE_G2             = 535       ; $0217
NOTE_GS2            = 567       ; $0237
NOTE_A2             = 601       ; $0259
NOTE_AS2            = 636       ; $027C
NOTE_B2             = 674       ; $02A2
NOTE_C3             = 714       ; $02CA (Theme root)
NOTE_D3             = 802       ; $0322
NOTE_DS3            = 850       ; $0352 (Theme minor 3rd)
NOTE_E3             = 900       ; $0384
NOTE_F3             = 954       ; $03BA
NOTE_G3             = 1070      ; $042E (Theme 5th)
NOTE_GS3            = 1134      ; $046E
NOTE_A3             = 1201      ; $04B1
NOTE_AS3            = 1272      ; $04F8 (Theme minor 7th)
NOTE_B3             = 1349      ; $0545
NOTE_C4             = 1429      ; $0595
NOTE_D4             = 1604      ; $0644 (Player laser base)
NOTE_DS4            = 1700      ; $06A4
NOTE_E4             = 1800      ; $0708
NOTE_F4             = 1907      ; $0773
NOTE_G4             = 2141      ; $085D
NOTE_A4             = 2403      ; $0963 (Mystery UFO warble carrier)
NOTE_AS4            = 2544      ; $09F0
NOTE_B4             = 2697      ; $0A89
NOTE_C5             = 2858      ; $0B2A
