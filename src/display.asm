; ==============================================================================
; The room display (bank 6): vblank setup, the kernel, and everything they read while drawing: the wall maps, the
; sprites, the colours. A bank only sees its own ROM, so the maps live with the code that draws them. Bank 0 calls
; Display once a frame.
; ==============================================================================

Display subroutine
    jsr VBlankWork
.wait
    lda INTIM
    bne .wait
    jmp Kernel

; ------------------------------------------------------------------ vertical blank
VBlankWork subroutine
    ldx torch
    lda ColPF,x
    sta COLUPF
    lda ColBG,x
    sta COLUBK
    lda won
    beq .notWon
    lda frame
    sta COLUBK
.notWon
    lda #COL_PLAYER
    sta COLUP0
    lda #COL_ITEM
    sta COLUP1
    lda #0
    sta NUSIZ1
    lda #SHOT_W
    sta NUSIZ0              ; player 0 single, missile 0 as wide as the shot
    lda #0
    sta VDELP0
    sta VDELP1
    sta ENAM0
    sta ENAM1
    sta ENABL
    sta GRP0
    sta GRP1
    sta PF0
    sta PF1
    sta PF2
    lda #1
    sta CTRLPF              ; reflected playfield
    lda face
    sta REFP0
    ldx #2                  ; stand, unless he stepped this frame
    lda moving
    beq .frame
    ldx #0                  ; else walk A / walk B
    lda frame               ; every 8 frames of walking
    and #8
    beq .frame
    ldx #1
.frame
    lda PlayerLo,x
    sec
    sbc py
    sta pptr
    lda PlayerHi,x
    sbc #0
    sta pptr+1
    lda face
    and #8
    beq .right
    lda px
    sec
    sbc #8-PW               ; mirrored: the sprite's empty columns are on its left now
    jmp .place
.right
    lda px
.place
    ldx #0
    jsr PosObj
    lda shx
    ldx shn
    bne .mx
    lda #HUD_X              ; no shot: any x in range (PosObj's divide loop must not run away)
.mx
    clc
    adc #CURADJ             ; (a missile strobe, like the ball's, lands a pixel left of a player's)
    ldx #2                  ; PosObj reaches RESM0 / HMM0 with X = 2
    jsr PosObj
    lda room
    cmp #ROOM_PLANE
    bne .noMarkers
    lda #COL_CABIN          ; the plane: cabin colours, the slot markers (missile 1 left, the ball right) 8 wide
    sta COLUPF
    sta COLUP1
    lda #$30
    sta NUSIZ1
    lda #$31
    sta CTRLPF
    lda #0
    sta VDELBL
    lda #MK_LX+CURADJ
    ldx #3
    jsr PosObj
    lda #MK_RX+CURADJ
    ldx #4
    jsr PosObj
.noMarkers
    lda room
    cmp #ROOM_MAZE
    bne .noForest
    lda #COL_TREES
    sta COLUPF
    lda #COL_FOREST
    sta COLUBK
.noForest
    lda room
    sec
    sbc #ROOM_VILLAGE
    cmp #16
    bcs .noVillage
    tax
    cmp #ROOM_STORE-ROOM_VILLAGE
    bne .notStore
    ldy #5
    sty NUSIZ1              ; what the store sells is shown big
.notStore
    lda VilPF,x
    sta COLUPF
    lda VilBG,x
    sta COLUBK
    lda #0
    sta mk
    sta VDELBL
    ldy VilBall,x
    beq .noPlug
    lda #$21
    sta CTRLPF              ; the ball 4 wide, like a column of the playfield
    cpy #1
    bne .plugRight
    sta WSYNC               ; at the left edge: strobed in the blank it lands on pixel 2, and HMOVE takes it to 0
    sta RESBL
    lda #$20
    sta HMBL
    bne .plugOn
.plugRight
    lda #156+CURADJ
    ldx #4
    jsr PosObj
.plugOn
    ldy #4                  ; mk bit 2: the kernel shifts it into ENABL
.noPlug
    sty mk+1
.noVillage
    sta WSYNC
    sta HMOVE
    sta WSYNC
    sta HMCLR
    lda room                ; the tables of this room, gate open or closed
    asl
    ora gate
    tax
    lda VariantBase,x
    sta rowG
    lda #0
    sta row
    sta row8
    PREP
    lda nIptr
    sta iptr
    lda nIptr+1
    sta iptr+1
    lda nCurX
    sta curX
    lda shy                 ; the shot's pattern pointer, offset so that Y (the screen line) indexes it:
    ldx shn                 ; ShotPat + 160 - shy. Without a shot, shy = 160 reads only zeros.
    bne .shot
    lda #160
.shot
    sta mptr+1
    lda #<(ShotPat+160)
    sec
    sbc mptr+1
    sta mptr
    lda #>(ShotPat+160)
    sbc #0
    sta mptr+1
    rts

    include "kernel.asm"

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


; Mayapore, by room: walls, ground, and the closed side exit to plug (0 none, 1 left, 2 right)
VilPF:
    .byte $C6, $24, $1A, $28, $64, $A6, $06, $0C
    ds 8, $C4
VilBG:
    .byte $E2, $00, $42, $F2, $00, $00, $D0, $E4
    ds 8, $D0
VilBall:
    .byte 1, 0, 0, 2, 1, 0, 0, 2
    .byte 1, 0, 0, 2, 1, 0, 0, 2

; dark room, then lit by the torch
ColPF:
    .byte $04, $2A
ColBG:
    .byte $00, $F2

; colour of a floor object by id (index = id, plus $40 when LIT): items and the save point gold, all the people the
; same blue, so the one the bartender points out (gold) is the only one that stands out
IdColor:
    .byte 0
    ds 8, COL_ITEM                                      ; 1-8: items
    .byte $38, $8E                                      ; 9 bonfire, 10 a person's legs
    .byte $8E, $8E, $8E, $8E, $8E, $8E, $0E, $C8        ; 11-18: people, guard, priest, mayor
    .byte $0A, $0E, COL_ITEM, COL_ITEM, $00             ; 19-23: statue, ghost, the store's goods, the passage
    .byte $0A, $0E, COL_ITEM, COL_ITEM, $00             ; 24-28: their lower halves
    ds $40-29, 0
    ds 19, COL_ITEM                                     ; the same ids, LIT
    .byte $0A, $02, COL_ITEM, COL_ITEM, $00
    .byte $0A, $02, COL_ITEM, COL_ITEM, $00

    include "../gen/sprites.inc"
