; ---- room and sprites (generated from art/)
    include "../gen/room.inc"

; column -> bit, in PF0 (cols 0-3), PF1 (4-11), PF2 (12-19)
ColMask:
    .byte $10,$20,$40,$80
    .byte $80,$40,$20,$10,$08,$04,$02,$01
    .byte $01,$02,$04,$08,$10,$20,$40,$80

PlayerLo:                   ; walk A, walk B, stand
    .byte <PlayerGfx, <PlayerGfx2, <PlayerGfx3
PlayerHi:
    .byte >PlayerGfx, >PlayerGfx2, >PlayerGfx3

ProbeDY:
    .byte 0, 7, 15, 23      ; at most 8 lines apart, so a one row wall can not slip between

ItemOff:                    ; offset of an item's glyph in ItemGfx
    .byte 0,8,16,24,32

; items by id: 1 key, 2 whip, 3 torch, 4 gem. Screen x - BIAS, and the room row.
ItemInitX:
    .byte 0, 100-BIAS, 32-BIAS, 120-BIAS, 60-BIAS
ItemInitRow:
    .byte 0, 14, 11, 6, 3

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
