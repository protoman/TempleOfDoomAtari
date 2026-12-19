    IF MAPSET == 2
TemplePF:                   ; bells, gallery (pits and walls alike), ritual, dungeon, library, hall, and the dungeon's rooms
    .byte $28, $00, $36, $23, $F4, $08, $43, $A3, $63, $13, $83, $24, $C3
TempleBG:
    .byte $00, $F4, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
    ENDIF

; (after the sprites: ahead of them there is no room to spare before their page)
; Mayapore, by room: walls, ground, and the closed side exit to plug (0 none, 1 left, 2 right)
    IF MAPSET == 2
VilPF:                      ; (the dinner room's; what follows is read for the other rooms, and set again further down)
    .byte $06
VilBG:
    .byte $00
VilBall:
    .byte 1, 0, 2, 0, 0, 1, 2, 1                        ; dinner, test room, bells, gallery, ritual, dungeon, library, hall
    .byte 0, 0, 2, 1, 0, 0, 2                           ; the dungeon: A, insect, B, wall, C, sun, D
    ELSE
VilPF:
    .byte $C6, $24, $1A, $28, $64, $A6, $06, $0C
    ds 7, $C4
    .byte $18, $06
VilBG:
    .byte $E2, $00, $42, $F2, $00, $00, $D0, $E4
    ds 8, $D0
    .byte $00
VilBall:
    .byte 1, 0, 0, 2, 1, 0, 0, 2
    .byte 1, 0, 0, 2, 1, 0, 0, 2, 0
    ENDIF


