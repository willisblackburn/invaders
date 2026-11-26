; ==============================================================================
; src/os.inc - VC83 OS API & Hardware Keyboard Registers
; ==============================================================================

; --- CPU Bank Select Registers ($00-$03) ---
BANK_SELECT_A       = $00       ; Window A ($A000-$AFFF)
BANK_SELECT_B       = $01       ; Window B ($B000-$BFFF)
BANK_SELECT_C       = $02       ; Window C ($C000-$CFFF)
BANK_SELECT_D       = $03       ; Window D ($D000-$DFFF)

; --- OS API Zero-Page Argument Slots ($20-$38) ---
arg1                = $20       ; Argument 1
arg2                = $21       ; Argument 2
arg3                = $22       ; Argument 3
arg4                = $23       ; Argument 4
arg_ptr             = $24       ; 24-bit bus address pointer (offset_l, offset_h, segment)
arg5                = $26       ; Argument 5 / segment

; OS Dedicated I/O Buffers & Pointers
path_ptr            = $31       ; Pointer to path string (16-bit address)
path_len            = $33       ; Length of path string
io_ptr              = $34       ; Buffer offset (16-bit address)
io_seg              = $36       ; Buffer bus segment
io_len              = $37       ; Buffer length (16-bit word)

; --- OS Kernel API Jump Vectors ($E000-$E030) ---
API_EXEC            = $E000     ; EXEC program / reload OS
API_VCGALAYER       = $E003     ; Configure VCGA graphics layer
API_OPEN            = $E006     ; Open I/O channel
API_CLOSE           = $E009     ; Close I/O channel
API_GET             = $E00C     ; Read byte from channel
API_PUT             = $E00F     ; Write byte to channel
API_READ            = $E012     ; Read record from channel
API_WRITE           = $E015     ; Write record to channel
API_STATUS          = $E018     ; Get device status
API_XIO             = $E01B     ; Extended I/O command
API_DEVADD          = $E01E     ; Register device driver
API_LOAD            = $E021     ; Load data through DST bus accelerator
API_BUFALLOC        = $E024     ; Allocate sector buffer
API_BUFFREE         = $E027     ; Free sector buffer
API_READLINE        = $E02A     ; Read line from channel

; --- File Open Modes ---
OPEN_READ           = 0         ; Read data
OPEN_CREATE         = 1         ; Create and open for read/write
OPEN_READ_WRITE     = 2         ; Read/write
OPEN_APPEND         = 3         ; Append data

; --- Extended I/O (XIO) Commands ---
XIO_SEEK            = $01       ; Set 24-bit file position
XIO_TELL            = $02       ; Get 24-bit file position

; --- OS Error Codes ---
ERR_ARGUMENT        = $01       ; Argument out of range
ERR_CHANNEL_OPEN    = $02       ; Channel already open
ERR_CHANNEL_CLOSED  = $03       ; Channel not open
ERR_DEVICE          = $04       ; Device not found
ERR_MODE            = $05       ; Operation not permitted
ERR_NOT_SUPPORTED   = $06       ; Feature not supported
ERR_TABLE_FULL      = $07       ; Device table full
ERR_EOF             = $08       ; End of file reached
ERR_NOT_FOUND       = $09       ; File not found
ERR_IO              = $0A       ; Hardware I/O error
ERR_FILESYSTEM      = $0B       ; Invalid FAT32 filesystem

; --- Direct Hardware Keyboard Registers ---
; Mapped into Window D ($D000-$DFFF) when BANK_SELECT_D = $E0
KBD_BASE            = $D000
KBD_FIFO_LEVEL      = $D080     ; Bit 7: overflow, Bits 6:0: count
KBD_FIFO_DATA       = $D081     ; Pop character/scancode
KBD_FIFO_BUCKY      = $D082     ; Modifiers at instant of key press
KBD_INST_BUCKY      = $D083     ; Live modifier keys (Bit 1: LShift, Bit 2: RShift)
KBD_OPTIONS         = $D084     ; Bit 0: raw scancode mode
KBD_STATUS          = $D085     ; Status flags
KBD_KEY_STATES      = $D086     ; 10-byte bitmask array ($D086-$D08F, 80 keys)

; Critical Matrix Keycodes (Formula: reg = KBD_KEY_STATES + (code >> 3), bit = 1 << (code & 7))
KEY_ESC             = 1         ; Reg $D086, Bit 1 ($02)
KEY_LSHIFT          = 31        ; Reg $D089, Bit 7 ($80)
KEY_SPACE           = 45        ; Reg $D08B, Bit 5 ($20)
KEY_LEFT            = 48        ; Reg $D08C, Bit 0 ($01)
KEY_DOWN            = 49        ; Reg $D08C, Bit 1 ($02)
KEY_RIGHT           = 50        ; Reg $D08C, Bit 2 ($04)
KEY_BACKSPACE       = 54        ; Reg $D08C, Bit 6 ($40)
KEY_ENTER           = 64        ; Reg $D08E, Bit 0 ($01)
KEY_RSHIFT          = 68        ; Reg $D08E, Bit 4 ($10)
KEY_UP              = 69        ; Reg $D08E, Bit 5 ($20)

; --- Direct Hardware Joystick GPIO Registers ---
; Mapped into Window D ($D000-$DFFF) when BANK_SELECT_D = $E0
; Physical bases: Joystick 1 = $E0A00, Joystick 2 = $E0B00 (GPIO_DATA_IN at +$11)
JOY1_GPIO_IN        = $DA11     ; Joystick 1 GPIO_DATA_IN ($E0A11), active-low
JOY2_GPIO_IN        = $DB11     ; Joystick 2 GPIO_DATA_IN ($E0B11), active-low

; Standard Atari Joystick Pin Bitmasks (active-low: 0 = pressed, 1 = released)
JOY_BIT_UP          = $01       ; Bit 0: Up
JOY_BIT_DOWN        = $02       ; Bit 1: Down
JOY_BIT_LEFT        = $04       ; Bit 2: Left
JOY_BIT_RIGHT       = $08       ; Bit 3: Right
JOY_BIT_FIRE        = $10       ; Bit 4: Fire
