; ==============================================================================
; src/config.inc - System Configuration & Game Tuning Constants
; ==============================================================================

; --- CPU Banking Window Selections ---
BANK_SHIELDS        = $81       ; Window A ($A000-$AFFF): Layer 1 Shields VRAM ($81000)
BANK_TILERAM_2      = $A2       ; Window B ($B000-$BFFF): Tile RAM Bank 2 ($A2000)
BANK_TILERAM_3      = $A3       ; Window B ($B000-$BFFF): Tile RAM Bank 3 ($A3000)
BANK_VCSS           = $C0       ; Window C ($C000-$CFFF): VCSS Audio & Wave RAM ($C0000)
BANK_VCGA           = $B0       ; Window D ($D000-$DFFF): VCGA Registers & Palette RAM ($B0000)
BANK_KEYBOARD       = $E0       ; Window D ($D000-$DFFF): Hardware Keyboard Matrix ($E0000)

; --- Video & Framing Constants ---
SCREEN_WIDTH        = 720
SCREEN_HEIGHT       = 480
ACTIVE_X            = 40        ; Screen X offset for centered 640x400 active area
ACTIVE_Y            = 40        ; Screen Y offset for centered 640x400 active area
ACTIVE_WIDTH        = 640       ; Centered screen width
ACTIVE_HEIGHT       = 400       ; Centered screen height
LOGICAL_WIDTH       = 320       ; Active area logical width (at 2X stretch)
LOGICAL_HEIGHT      = 200       ; Active area logical height (at 2X stretch)
STRETCH_2X          = $05       ; VCGA Stretch register: 2X width (%01) + 2X height (%01 << 2)

; --- Layer Memory Allocations & Offsets ---
; Layer 0: Tilemap HUD & Title Screen (40x25 tiles, 4bpp)
L0_VRAM_OFFSET      = $0000     ; Byte offset in VRAM ($80000)
L0_WORD_ADDR        = $0000     ; L0_VRAM_OFFSET / 8
L0_BYTE_STRIDE      = 40        ; 40 characters per row
L0_WORD_STRIDE      = 5         ; L0_BYTE_STRIDE / 8

; Layer 1: Shields 2bpp Bitmap (320x32, covers logical Y=144..175)
L1_VRAM_OFFSET      = $1000     ; Byte offset in VRAM ($81000)
L1_WORD_ADDR        = $0200     ; $1000 / 8
L1_BYTE_STRIDE      = 80        ; 320 pixels / 4 px per byte = 80 bytes
L1_WORD_STRIDE      = 10        ; L1_BYTE_STRIDE / 8
L1_LOGICAL_Y        = 144
L1_LOGICAL_H        = 32

; Layer 2: Invaders 4bpp Bitmap (320x152, covers logical Y=28..179)
L2_VRAM_OFFSET      = $2000     ; Byte offset in VRAM ($82000)
L2_WORD_ADDR        = $0400     ; $2000 / 8
L2_BYTE_STRIDE      = 160       ; 320 pixels / 2 px per byte = 160 bytes
L2_WORD_STRIDE      = 20        ; L2_BYTE_STRIDE / 8
L2_LOGICAL_Y        = 28
L2_LOGICAL_H        = 152

; Layer 3: Starfield 4bpp Bitmap (320x200, covers logical Y=0..199)
L3_VRAM_OFFSET      = $8000     ; Byte offset in VRAM ($88000)
L3_WORD_ADDR        = $1000     ; $8000 / 8
L3_BYTE_STRIDE      = 160       ; 320 pixels / 2 px per byte = 160 bytes
L3_WORD_STRIDE      = 20        ; L3_BYTE_STRIDE / 8

; --- Hardware Sprite Identifiers ---
SPRITE_TANK_ROOT    = 0         ; Sprites 0-3: Melded Group 0 (Player Tank)
SPRITE_UFO_ROOT     = 4         ; Sprites 4-7: Melded Group 1 (Mystery UFO)
SPRITE_PLAYER_MISSILE = 8       ; Sprite 8: Player Missile
SPRITE_INV_MISSILE0 = 9         ; Sprites 9-11: Invader Missiles 0-2
SPRITE_INV_MISSILE1 = 10
SPRITE_INV_MISSILE2 = 11

; --- Game Tuning & Rules ---
INITIAL_LIVES       = 3         ; 3 starting tanks
BONUS_LIFE_SCORE    = 1500      ; 1,500 points awards extra tank
INVADERS_TOTAL      = 55        ; 11 cols x 5 rows
INVADERS_ROWS       = 5
INVADERS_COLS       = 11
INVADER_STEP_PX     = 3         ; 3 logical pixels per step (tests sub-byte 4bpp shifting)
INVADER_DROP_PX     = 8         ; 8 logical pixels drop on edge bounce
WAVE_DROP_PX        = 8         ; Each wave starts 8px lower
MAX_WAVE_DROPS      = 5         ; Wraps after 5 waves

; Point Awards
SCORE_SQUID         = 30        ; Top row (Row 0)
SCORE_CRAB          = 20        ; Middle rows (Rows 1-2)
SCORE_OCTOPUS       = 10        ; Bottom rows (Rows 3-4)

; Movement Boundaries (Logical X)
TANK_MIN_X          = 16        ; Left edge stop
TANK_MAX_X          = 288       ; Right edge stop (288 + 16 = 304)
INVADER_MIN_X       = 16        ; Left edge stop (16..27, 16px from left border)
INVADER_MAX_X       = 292       ; Right edge stop (292..303, 16px from right border)
TANK_SPEED          = 2         ; Logical pixels per frame
MISSILE_PLAYER_SPD  = 4         ; Pixels up per frame
MISSILE_INV_SPD     = 2         ; Pixels down per frame

; Playfield Vertical Bands
TANK_LOGICAL_Y      = 184       ; Screen Y = 40 + (184 * 2) = 408
UFO_LOGICAL_Y       = 12        ; Screen Y = 40 + (12 * 2) = 64
SHIELD_TOP_Y        = 144       ; Screen Y = 40 + (144 * 2) = 328
SHIELD_BOTTOM_Y     = 175       ; Screen Y = 40 + (175 * 2) = 390
