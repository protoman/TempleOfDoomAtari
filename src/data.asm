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
    .byte 4, 12, 8, 12, 6, 12
SfxF:
    .byte 10, 24, 6, 5, 31, 20
SfxLen:
    .byte 6, 3, 10, 24, 8, 5

    include "../gen/sprites.inc"
