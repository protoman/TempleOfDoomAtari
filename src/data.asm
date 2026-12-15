; ---- room and sprites (generated from art/)
    include "../gen/room.inc"

PlayerLo:                   ; walk A, walk B, stand
    .byte <PlayerGfx, <PlayerGfx2, <PlayerGfx3
PlayerHi:
    .byte >PlayerGfx, >PlayerGfx2, >PlayerGfx3

; HUD underline of inventory slot 0-3. They are the middle four of the six HUD glyph
; positions (x 64-95), so PF2 holds the first two, PF0 (right half) the other two.
UlPF2:
    .byte $30,$C0,$00,$00
UlPF0:
    .byte $00,$00,$30,$C0

; dark room, then lit by the torch
ColPF:
    .byte $04, $2A
ColBG:
    .byte $00, $F2

SfxC:
    .byte 4, 12, 8, 12, 6, 12
SfxF:
    .byte 10, 24, 6, 5, 31, 20
SfxLen:
    .byte 6, 3, 10, 24, 8, 5

    include "../gen/sprites.inc"
