; ==============================================================================
; Bank 7: the world's data (rooms, fixed objects, the start state of the items) and the few
; routines that read it. Called with FAR from bank 0 only (FAR always returns through bank 0, so
; code in another bank can not call into here).
; What the kernel itself reads every frame (PF0/PF1 of the room, sprites) has to sit in bank 0.
; ==============================================================================
; items by id: 1 key, 2 whip, 3 torch, 4 revolver. The start of a new game, as the entries in the key:
; id | uses << 4 (7 = no limit), room, screen x - BIAS, row
ItemDefaults:
    .byte ID_KEY   | 1<<4, ROOM_TESTROOM, 100-BIAS, 14
    .byte ID_WHIP  | 7<<4, ROOM_TESTROOM,  32-BIAS, 11
    .byte ID_TORCH | 3<<4, ROOM_TESTROOM, 120-BIAS,  6
    .byte ID_REVOLVER | 7<<4, ROOM_TESTROOM, 130-BIAS, 3

; fixed objects of the rooms: room, id, screen x - BIAS, row. $FF ends the list.
StaticObjs:
    .byte ROOM_TESTROOM, ID_CHECK, 130-BIAS, 17
    ; the plane: the guard (tile 8, slot row 3: kernel rows 7-8). The slots are markers the kernel draws, not objects
    .byte ROOM_PLANE, ID_GUARD,   68-BIAS,  7
    ; the nightclub: the bartender behind the counter, a patron beside each of the four tables (on the side towards the
    ; middle: the colour of an object is set on the line before it is drawn, which is too late for x below ~30)
    .byte ROOM_NIGHTCLUB, ID_BARTENDER,  128-BIAS,  3       ; rows 3-4: at the far end of the corridor behind the counter
    .byte ROOM_NIGHTCLUB, ID_PATRON,      34-BIAS,  7       ; two rows each, no two people on the same rows
    .byte ROOM_NIGHTCLUB, ID_PATRON+1,   118-BIAS,  9
    .byte ROOM_NIGHTCLUB, ID_PATRON+2,    34-BIAS, 12
    .byte ROOM_NIGHTCLUB, ID_PATRON+3,   118-BIAS, 14
    .byte $FF

CopyDefault subroutine      ; the new-game entry of item `iter` (1..) -> SkBuf[0..3]
    lda iter
    sec
    sbc #1
    asl
    asl
    tax
    ldy #0
.copy
    lda ItemDefaults,x
    sta SkBuf,y
    inx
    iny
    cpy #4
    bne .copy
    rts

LoadStatic subroutine       ; the fixed objects of room `room` into free floor slots
    ldy #0
.next
    lda StaticObjs,y
    cmp #$FF
    beq .rts
    cmp room
    bne .skip
    ldx #1
.look
    lda fid,x
    beq .free
    inx
    cpx #6
    bcc .look
    bcs .skip               ; all five slots taken
.free
    lda StaticObjs+1,y
    ora #$80                ; loaded unarmed: you may be standing on it (a save was just loaded)
    sta fid,x
    lda StaticObjs+2,y
    sta fx,x
    lda StaticObjs+3,y
    sta fr,x
.skip
    iny
    iny
    iny
    iny
    jmp .next
.rts
    rts
