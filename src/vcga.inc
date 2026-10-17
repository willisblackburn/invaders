; ==============================================================================
; src/vcga.inc - VC83 Graphics Array (VCGA 2.0) Equates
; Mapped into CPU Window D ($D000-$DFFF) when BANK_SELECT_D = $B0
; ==============================================================================

VCGA_BASE           = $D000

; --- Layer Register Base Addresses ---
VCGA_L0_BASE        = VCGA_BASE + $00   ; Layer 0: HUD & Text
VCGA_L1_BASE        = VCGA_BASE + $20   ; Layer 1: Shields
VCGA_L2_BASE        = VCGA_BASE + $40   ; Layer 2: Invaders
VCGA_L3_BASE        = VCGA_BASE + $60   ; Layer 3: Starfield

; Layer Register Relative Offsets
L_X                 = 0         ; 16-bit signed screen X
L_Y                 = 2         ; 16-bit signed screen Y
L_WIDTH             = 4         ; 16-bit unsigned width
L_HEIGHT            = 6         ; 16-bit unsigned height
L_BASE_ADDR         = 8         ; 16-bit word address (VRAM offset >> 3)
L_STRIDE            = 10        ; 16-bit word stride (line stride >> 3)
L_MODE              = 12        ; 8-bit mode (0=Off, 1=Bitmap, 2=Tilemap)
L_ATTR              = 13        ; 8-bit attributes
L_STRETCH           = 14        ; 8-bit stretch (bits 1:0 width, bits 3:2 height)
L_COLOR_SHIFT       = 15        ; 8-bit color shift
L_HSCROLL           = 16        ; 8-bit horizontal pixel scroll (0-63)
L_VSCROLL           = 17        ; 8-bit vertical sub-tile scroll (0-7)

; Layer Modes
LAYER_MODE_OFF      = 0
LAYER_MODE_BITMAP   = 1
LAYER_MODE_TILEMAP  = 2

; Attributes Register Bitfields
ATTR_BPP_8          = 0
ATTR_BPP_4          = 1
ATTR_BPP_2          = 2
ATTR_BPP_1          = 3
ATTR_TRANSPARENT    = $80       ; Bit 7 = 1 makes color 0 transparent

; Stretch Bitfields
STRETCH_W_1X        = 0
STRETCH_W_2X        = 1
STRETCH_W_4X        = 2
STRETCH_H_1X        = (0 << 2)
STRETCH_H_2X        = (1 << 2)
STRETCH_H_4X        = (2 << 2)

; --- VCGA Global Registers ($D080-$D089) ---
VCGA_BG_PALETTE     = VCGA_BASE + $80   ; Background palette (0-3)
VCGA_BG_COLOR       = VCGA_BASE + $81   ; Background color index (0-255)
VCGA_IRQ_CTRL       = VCGA_BASE + $82   ; Bit 0: IRQ enable (access clears IRQ)
VCGA_IRQ_LINE       = VCGA_BASE + $83   ; 16-bit signed raster scanline
VCGA_SPRITE_LAYER   = VCGA_BASE + $85   ; Sprite group layer depth slotting
VCGA_SPRITE_MELD    = VCGA_BASE + $86   ; 8-bit bitmask enabling 2x2 sprite melding
VCGA_FRAME_CNT      = VCGA_BASE + $87   ; 24-bit hardware frame counter (LE)

; --- Hardware Sprite Registers ($D100-$D1FF) ---
VCGA_SPRITE_BASE    = VCGA_BASE + $100  ; Sprites 0-31 (8 bytes each)
SPRITE_STRIDE       = 8

; Sprite Register Offsets
S_X                 = 0         ; 16-bit signed screen X
S_Y                 = 2         ; 16-bit signed screen Y
S_TILE              = 4         ; 8-bit tile pattern index
S_ATTR              = 5         ; 8-bit attributes (bpp, palette, tileset, transparency)
S_FLAGS             = 6         ; 8-bit flags / stretch
S_COLOR_SHIFT       = 7         ; 8-bit color shift

; Sprite Flags Bits
SPRITE_ENABLE       = $80       ; Bit 7: 1 = sprite visible
SPRITE_Z_OVERRIDE   = $40       ; Bit 6: 1 = render in front of all layers
SPRITE_VFLIP        = $20       ; Bit 5: vertical flip
SPRITE_HFLIP        = $10       ; Bit 4: horizontal flip

; --- Palette RAM ($D800-$DFFF) ---
VCGA_PALETTE_BASE   = VCGA_BASE + $800  ; 4 palettes x 256 colors x 2 bytes (RGB555)
PALETTE_0           = VCGA_PALETTE_BASE + $000  ; Layer 0 (HUD & Arcade Font)
PALETTE_1           = VCGA_PALETTE_BASE + $200  ; Layer 1 (Shields)
PALETTE_2           = VCGA_PALETTE_BASE + $400  ; Layer 2 (Invaders & UFO)
PALETTE_3           = VCGA_PALETTE_BASE + $600  ; Layer 3 (Starfield)
PALETTE_SIZE        = 512       ; 256 words = 512 bytes per palette
