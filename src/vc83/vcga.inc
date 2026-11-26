; ==============================================================================
; vc83/vcga.inc - VC83 Graphics Array (VCGA 2.0) & Memory Banking Equates
; Mapped into CPU Window D ($D000-$DFFF) when BANK_SELECT_D = $B0
; ==============================================================================

; --- VC83 Memory Banking Constants ---
BANK_SHIELDS        = $81           ; Layer 1 VRAM ($81000-$81FFF) -> Window A ($A000)
BANK_INVADERS_1     = $82           ; Layer 2 VRAM Start ($82000)
BANK_INVADERS_2     = $83
BANK_STARFIELD_1    = $88           ; Layer 3 VRAM Start ($88000)
BANK_STARFIELD_2    = $89
BANK_CHARSET        = $A2           ; Custom Arcade Font & UI Tiles ($A2000)
BANK_SPRITES        = $A3           ; Hardware Sprite Tiles 128..255 ($A3000)
BANK_VCGA           = $B0           ; VCGA Registers & Palettes ($B0000) -> Window D ($D000)
BANK_VCSS           = $C0           ; VCSS Sound Registers ($C0000) -> Window C ($C000)
BANK_KEYBOARD       = $E0           ; Hardware Keyboard Matrix ($E0000) -> Window D ($D000)

SHIELD_BUF_BASE     = $A000         ; Shield 2bpp bitmap mapped into Window A

; --- Screen & Layer Geometry ---
ACTIVE_X            = 104           ; 848x480 active area X offset
ACTIVE_Y            = 40            ; 848x480 active area Y offset
STRETCH_2X          = $05           ; 2x Horizontal (1) | 2x Vertical (1 << 2)

; --- Layer 0: HUD Tilemap (40x25, 4bpp, Bank $A2) ---
L0_VRAM_OFFSET      = $0000         ; $80:0000 (1,000 bytes)
L0_BYTE_STRIDE      = 40

; --- Layer 1: Bunker Shields (320x32, 2bpp, Y=144..175) ---
L1_VRAM_OFFSET      = $1000         ; $80:1000 ($81000, 2,560 bytes)
L1_BYTE_STRIDE      = 80            ; 320 pixels / 4 pixels per byte
L1_LOGICAL_Y        = 144
L1_LOGICAL_H        = 32

; --- Layer 2: Invader Fleet Playfield (320x152, 4bpp, Y=28..179) ---
L2_VRAM_OFFSET      = $2000         ; $80:2000 ($82000, 24,320 bytes)
L2_BYTE_STRIDE      = 160           ; 320 pixels / 2 pixels per byte
L2_LOGICAL_Y        = 28
L2_LOGICAL_H        = 152

; --- Layer 3: Twinkling Starfield (320x200, 4bpp) ---
L3_VRAM_OFFSET      = $8000         ; $80:8000 ($88000, 32,000 bytes)
L3_BYTE_STRIDE      = 160

; --- Hardware Sprite Assignments (VCGA 2.0) ---
SPRITE_TANK_ROOT    = 0             ; Sprites 0..3 (Group 0, Melded 16x16)
SPRITE_UFO_ROOT     = 4             ; Sprites 4..7 (Group 1, Melded 16x16)
SPRITE_PLAYER_MISSILE = 8           ; Sprite 8 (8x8)
SPRITE_INV_MISSILE0 = 9             ; Sprite 9 (8x8)
SPRITE_INV_MISSILE1 = 10            ; Sprite 10 (8x8)
SPRITE_INV_MISSILE2 = 11            ; Sprite 11 (8x8)
SPRITE_EXP0_ROOT    = 12            ; Sprites 12..15 (Group 3, Melded 16x16)
SPRITE_EXP1_ROOT    = 16            ; Sprites 16..19 (Group 4, Melded 16x16)
SPRITE_EXP2_ROOT    = 20            ; Sprites 20..23 (Group 5, Melded 16x16)
SPRITE_EXP3_ROOT    = 24            ; Sprites 24..27 (Group 6, Melded 16x16)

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
L_MODE              = 12        ; 8-bit mode (bit 0: enable, bit 1: tilemap, bits 3:2: attr_mode)
L_ATTR              = 13        ; 8-bit attributes
L_STRETCH           = 14        ; 8-bit stretch (bits 1:0 width, bits 3:2 height)
L_COLOR_SHIFT       = 15        ; 8-bit color shift
L_HSCROLL           = 16        ; 8-bit horizontal pixel scroll (0-63)
L_VSCROLL           = 17        ; 8-bit vertical sub-tile scroll (0-7)
L_ATTR_OFFSET       = 18        ; 16-bit VRAM attribute offset (bits 2:0 ignored)
L_SPRITES_BELOW     = 20        ; 8-bit count of lowest-priority sprites slotted below this layer

; Layer Modes
LAYER_MODE_OFF      = 0
LAYER_MODE_BITMAP   = 1
LAYER_MODE_TILEMAP  = 3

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

; --- VCGA Global Registers ($D080-$D08A) ---
VCGA_BG_PALETTE     = VCGA_BASE + $80   ; Background palette (0-3)
VCGA_BG_COLOR       = VCGA_BASE + $81   ; Background color index (0-255)
VCGA_FRAME_CNT      = VCGA_BASE + $82   ; 24-bit hardware frame counter (LE, $82-$84)
VCGA_SPRITE_MELD    = VCGA_BASE + $86   ; 8-bit bitmask enabling 2x2 sprite melding
VCGA_IRQ_CTRL       = VCGA_BASE + $87   ; Bit 0: scanline IRQ enable
VCGA_IRQ_STATUS     = VCGA_BASE + $88   ; Bit 0: scanline IRQ status (write 1 to clear)
VCGA_IRQ_LINE       = VCGA_BASE + $89   ; 16-bit signed raster scanline ($89-$8A)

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
