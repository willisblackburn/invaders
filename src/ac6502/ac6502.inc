; ==============================================================================
; ac6502/ac6502.inc - AC6502 Hardware, BIOS Kernal, SID, VIA, & PICOVDP Equates
; ==============================================================================

; --- Zero Page System Pointers ($02-$39) ---
STR_PTR             := $02              ; 2 bytes: Null-terminated filename pointer

; --- System Variables ($0300-$03FF) ---
IRQ_PTR             := $0300            ; 2 bytes: IRQ handler vector
BRK_PTR             := $0302            ; 2 bytes: BRK handler vector
NMI_PTR             := $0304            ; 2 bytes: NMI handler vector
HW_PRESENT          := $030D            ; 1 byte: Detected hardware bitmask
FS_FILE_SIZE        := $034A            ; 2 bytes: File size for FsSaveFileAddr / FsLoadFileAddr
FS_IO_ADDR          := $037F            ; 2 bytes: Target address for FsLoadFileAddr / FsSaveFileAddr

; HW_PRESENT bits:
HW_CF               = %00001000         ; Bit 3: CompactFlash storage card ($8C00)
HW_GPIO             = %00100000         ; Bit 5: 65C22 VIA GPIO card ($9400)
HW_SID              = %01000000         ; Bit 6: SID sound card ($9800)
HW_VID              = %10000000         ; Bit 7: Video card ($9C00)

; --- Kernal Jump Table ($A000-$A0FF) ---
ReadBuffer          := $A009
BufferSize          := $A00C
InitSID             := $A02D
SidSilence          := $A036
ReadJoystick1       := $A048
ReadJoystick2       := $A04B
KernalInit          := $A078
FsLoadFileAddr      := $A07E
FsSaveFileAddr      := $A081
KBDisable           := $A099
KBEnable            := $A09C

; --- GPIO / Input Board (65C22 VIA) (IO 6: $9400-$940F) ---
GPIO_PORTB          := $9400            ; Port B: matrix keyboard / joystick 1 / matrix col select
GPIO_PORTA          := $9401            ; Port A: PS/2 keyboard / joystick 2 (with handshake)
GPIO_IFR            := $940D            ; Interrupt flag register
GPIO_ORA            := $940F            ; Port A (no handshake): matrix row read / joystick 2
GPIO_INT_CB1        = %00010000         ; Bit 4: CB1 (matrix keyboard byte ready)
GPIO_INT_CA1        = %00000010         ; Bit 1: CA1 (PS/2 keyboard byte ready)

; --- Sound Card (SID / ARMSID) (IO 7: $9800-$981C) ---
SID_BASE            := $9800
SID_V1_FREQ_LO      := $9800
SID_V1_FREQ_HI      := $9801
SID_V1_PW_LO        := $9802
SID_V1_PW_HI        := $9803
SID_V1_CTRL         := $9804
SID_V1_AD           := $9805
SID_V1_SR           := $9806

SID_V2_FREQ_LO      := $9807
SID_V2_FREQ_HI      := $9808
SID_V2_PW_LO        := $9809
SID_V2_PW_HI        := $980A
SID_V2_CTRL         := $980B
SID_V2_AD           := $980C
SID_V2_SR           := $980D

SID_V3_FREQ_LO      := $980E
SID_V3_FREQ_HI      := $980F
SID_V3_PW_LO        := $9810
SID_V3_PW_HI        := $9811
SID_V3_CTRL         := $9812
SID_V3_AD           := $9813
SID_V3_SR           := $9814

SID_FC_LO           := $9815
SID_FC_HI           := $9816
SID_RES_FILT        := $9817
SID_MODE_VOL        := $9818

SID_CTRL_GATE       = %00000001
SID_CTRL_TRIANGLE   = %00010000
SID_CTRL_SAWTOOTH   = %00100000
SID_CTRL_PULSE      = %01000000
SID_CTRL_NOISE      = %10000000

; --- Video Card (PICOVDP / TMS9918) (IO 8: $9C00-$9C01) ---
VC_DATA             := $9C00            ; R/W VRAM data port
VC_REG              := $9C01            ; Write address / register port
VC_STATUS           := $9C01            ; Read status register port

; PICOVDP Control Registers:
VDP_REG_MODE0       = $00
VDP_REG_MODE1       = $01               ; b6=DISP, b5=IE, b1=SPRSIZE(1=16x16), b0=SPRMAG
VDP_REG_COLOR       = $07
VDP_REG_VBANK       = $08               ; Bits 1:0 = VRAM bank (A15:A14)
VDP_REG_VINC        = $09               ; Signed 8-bit auto-increment stride
VDP_REG_IRQEN       = $0A
VDP_REG_PALBASE     = $0C               ; Palette base (* $400; $3F = $FC00)
VDP_REG_VMODE       = $0D               ; $04 = Full (320x240, 40x30 cells of 8x8)
VDP_REG_STATSEL_A   = $0F

VDP_REG_L0NAME      = $10               ; Layer 0 Name Table (* $400)
VDP_REG_L0ATTR      = $11               ; Layer 0 Attribute Table (* $400)
VDP_REG_L0PAT       = $12               ; Layer 0 Pattern Table (* $800)
VDP_REG_L0SCRX      = $13
VDP_REG_L0SCRY      = $14
VDP_REG_L0CTRL      = $15               ; b1:0=bpp, b3:2=attr src, b4=enable, b5=idx0 opaque
VDP_REG_L0PAL       = $16

VDP_REG_L1NAME      = $18               ; Layer 1 Name Table (* $400)
VDP_REG_L1ATTR      = $19               ; Layer 1 Attribute Table (* $400)
VDP_REG_L1PAT       = $1A               ; Layer 1 Pattern Table (* $800)
VDP_REG_L1SCRX      = $1B
VDP_REG_L1SCRY      = $1C
VDP_REG_L1CTRL      = $1D
VDP_REG_L1PAL       = $1E

VDP_REG_SPRATTR     = $20               ; Sprite Attribute Table (* $80)
VDP_REG_SPRPAT      = $21               ; Sprite Pattern Table (* $800)
VDP_REG_SPRCOUNT    = $22               ; Active sprite slots (0..64)
VDP_REG_SPRCTRL     = $23               ; b0=en, b1=col, b2=$D0 term, b3=det col, b5:4=bpp
VDP_REG_SPRLIMIT    = $24               ; Max sprites per line (1..32)
VDP_REG_SPRPAL      = $25

; --- AC6502 PICOVDP VRAM Layout (64 KB) ---
VRAM_L0_NAME        = $0000             ; Layer 0 Name Table (1200B, Starfield, L0NAME=$00)
VRAM_L1_NAME        = $1000             ; Layer 1 Name Table (1200B, HUD & Shields, L1NAME=$04)
VRAM_L1_ATTR        = $1800             ; Layer 1 Attr Table (1200B, per-cell subpal, L1ATTR=$06)
VRAM_SPR_ATTR       = $2000             ; Sprite Attr Table (256B, 64 slots x 4B, SPRATTR=$40)
VRAM_L0_PAT         = $4000             ; Layer 0 Pattern Table (Star tiles, L0PAT=$08)
VRAM_L1_PAT         = $8000             ; Layer 1 Pattern Table (Font & Shield tiles, L1PAT=$10)
VRAM_SPR_PAT        = $C000             ; Sprite Pattern Table (16x16 4bpp, SPRPAT=$18)
VRAM_PALETTE        = $FC00             ; Palette (512B, 256 x 12-bit RGB, PALBASE=$3F)

; Vertical centering offset for 320x200 playfield inside 320x240 Full mode:
AC_Y_OFFSET_PX      = 16                ; +16 pixels (+2 tile rows)
AC_ROW_OFFSET       = 2                 ; Logical row 0..24 -> Screen row 2..26

; Sprite Slot Assignments in Sprite Attribute Table ($2000):
AC_SPR_TANK         = 0                 ; Slot 0: Player Tank (16x16, Sub-palette 3)
AC_SPR_UFO          = 1                 ; Slot 1: Mystery UFO (16x16, Sub-palette 3)
AC_SPR_PMISSILE     = 2                 ; Slot 2: Player Missile (Sub-palette 3)
AC_SPR_IMISSILE0    = 3                 ; Slot 3: Invader Missile 0 (Sub-palette 3)
AC_SPR_IMISSILE1    = 4                 ; Slot 4: Invader Missile 1 (Sub-palette 3)
AC_SPR_IMISSILE2    = 5                 ; Slot 5: Invader Missile 2 (Sub-palette 3)
AC_SPR_INVADER_BASE = 6                 ; Slots 6..60: Invaders 0..54 (Sub-palette 2)
AC_SPR_EXP0         = 61                ; Slot 61: Explosion Particle 0 (Sub-palette 3)
AC_SPR_EXP1         = 62                ; Slot 62: Explosion Particle 1 (Sub-palette 3)
AC_SPR_EXP2         = 63                ; Slot 63: Explosion Particle 2 (Sub-palette 3)

; Sprite Pattern Indices (counting 8x8 tiles in $C000; 16x16 sprite uses 4 consecutive):
AC_PAT_INVADER_BASE = 0                 ; Patterns 0..32: 9 Invader/Explosion frames (f * 4)
AC_PAT_TANK         = 36                ; Pattern 36: Player Tank (16x16)
AC_PAT_UFO          = 40                ; Pattern 40: Mystery UFO (16x16)
AC_PAT_PMISSILE     = 44                ; Pattern 44: Player Missile
AC_PAT_IMISSILE_BASE = 48               ; Patterns 48..80: 9 Invader Missile frames (48 + idx * 4)
AC_PAT_EXP_UFO_BASE = 84                ; Patterns 84..96: 4 UFO Explosion frames (84 + f * 4)
AC_PAT_EXP_TANK_BASE = 100              ; Patterns 100..112: 4 Tank Explosion frames (100 + f * 4)

; Layer 1 Tile Index Base for the 24 Dynamic Bunker Shield Tiles (4 bunkers x 3 cols x 2 rows):
AC_TILE_SHIELD_BASE = 128               ; Tiles 128..151 at VRAM $9000..$92FF

; --- Shield 2bpp Bitmap Buffer in System RAM (BSS) ---
SHIELD_BUF_BASE     = shield_ram_buf
