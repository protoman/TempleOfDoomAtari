; ==============================================================================
; TEMPLE OF DOOM 2600 - 32K, F4 bankswitching (8 banks of 4K), NTSC
;   bank 0  everything, for now
;   bank 1-7 free. Every bank has the boot stub, the 2600 may power up in any of them.
; ==============================================================================
    processor 6502
    include "vcs.inc"
    include "ram.inc"

; ---- buttons, as ReadInput builds them
BTN_FIRE    = $01
BTN_UP      = $10
BTN_DOWN    = $20
BTN_LEFT    = $40
BTN_RIGHT   = $80

; ---- timer values for the blank areas (NTSC: 37 lines above the picture, 30 below)
T_VBLANK    = 44
T_OVER      = 36

BIAS        = 24        ; items are positioned from inside a line, 9 cycles (27 pixels) later than
                        ; the textbook routine, which lands 3 pixels right of its x.
                        ; Item x in RAM is screen x - BIAS, so that 0 can mean "no item".
POSADJ      = 3         ; PosObj puts the sprite this many pixels right of x, so it takes x-3
PW          = 6         ; player width in pixels, the first PW columns of the 8 bit sprite
PH          = 24        ; player height in lines (art/sprites.txt)
MAX_INV     = 4
HUD_X       = 48        ; left edge of the first of the six HUD glyphs

; ---- colours (NTSC)
COL_PLAYER  = $3E
COL_ITEM    = $1E
COL_HUD     = $1E
COL_SEP     = $0C
COL_SEL     = $0E       ; underline: idle
COL_ARMED   = $1E       ; fire held, will use the item on release
COL_CANCEL  = $42       ; fire held, but you changed the item: release does nothing

; ---- sound effects
SFX_PICK    = 0
SFX_SWAP    = 1
SFX_USE     = 2
SFX_OK      = 3
SFX_NO      = 4
SFX_DROP    = 5

HOMESPOT    = $FFF4     ; reading it selects bank 0

    MAC BANK
        org {1} * $1000
        rorg $F000
    ENDM

    MAC STUB
        org {1} * $1000 + $FE0
        rorg $FFE0
        lda HOMESPOT
        jmp ColdStart
        org {1} * $1000 + $FFC
        rorg $FFFC
        .word $FFE0, $FFE0
    ENDM

    seg code
    BANK 0
    include "game.asm"
    include "kernel.asm"
    include "data.asm"
    IF . > $FFE0
        ERR "bank 0 is full"
    ENDIF
    echo "bank 0 ends at", .
    STUB 0
    BANK 1
    STUB 1
    BANK 2
    STUB 2
    BANK 3
    STUB 3
    BANK 4
    STUB 4
    BANK 5
    STUB 5
    BANK 6
    STUB 6
    BANK 7
    STUB 7
