; ---- room and sprites (generated from art/)
    include "../gen/room.inc"

; The shot: the enable bit (bit 1) of ENAM0 for each screen line, read through a pointer offset by the shot's top line,
; like the player. Two lines on, zeros around; with shy = 160 the room only ever reads the zeros.
ShotPat:
    ds 160, 0
    .byte $02, $02
    ds 158, 0

PlayerLo:                   ; walk A, walk B, stand
    .byte <PlayerGfx, <PlayerGfx2, <PlayerGfx3
PlayerHi:
    .byte >PlayerGfx, >PlayerGfx2, >PlayerGfx3


; dark room, then lit by the torch
ColPF:
    .byte $04, $2A
ColBG:
    .byte $00, $F2

SfxC:
    .byte 4, 12, 8, 12, 6, 12, 1
SfxF:
    .byte 10, 24, 6, 5, 31, 20, 27
SfxLen:
    .byte 6, 3, 10, 24, 8, 5, 45

; colour of a floor object by id (index = id, plus $40 when LIT): items and the save point gold, all the people the
; same blue, so the one the bartender points out (gold) is the only one that stands out
IdColor:
    .byte 0, COL_ITEM, COL_ITEM, COL_ITEM, COL_ITEM, COL_ITEM
    .byte $8E, $8E, $8E, $8E, $8E, $8E, $8E, 0, 0, 0         ; 6-11 people and guard, 12 lower half
    ds $30, 0
    ds 16, COL_ITEM

    include "../gen/sprites.inc"
