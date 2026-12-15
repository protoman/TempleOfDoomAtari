; ==============================================================================
; Bank 7: the world's data (rooms, fixed objects, the start state of the items) and the few
; routines that read it. Called with FAR from bank 0 only (FAR always returns through bank 0, so
; code in another bank can not call into here).
; What the kernel itself reads every frame (PF0/PF1 of the room, sprites) has to sit in bank 0.
; ==============================================================================
    include "../gen/rooms.inc"

; items by id: 1 key, 2 whip, 3 torch, 4 gem. The start of a new game, as the entries in the key:
; id | uses << 4 (7 = no limit), room, screen x - BIAS, row
ItemDefaults:
    .byte ID_KEY   | 1<<4, 0, 100-BIAS, 14
    .byte ID_WHIP  | 7<<4, 0,  32-BIAS, 11
    .byte ID_TORCH | 3<<4, 0, 120-BIAS,  6
    .byte ID_GEM   | 7<<4, 1,  60-BIAS,  3      ; room 1 does not exist yet: in the key, never in RAM

; fixed objects of the rooms: room, id, screen x - BIAS, row. $FF ends the list.
StaticObjs:
    .byte 0, ID_CHECK, 130-BIAS, 17
    .byte $FF

LoadWalls subroutine        ; the room's PF2 into RAM, with the gate open if it is
    ldx #19
.pf
    lda RoomPF2,x
    sta rowPF2,x
    dex
    bpl .pf
    lda gate
    beq .rts
    jmp OpenGate
.rts
    rts

OpenGate subroutine         ; the gate rows of rowPF2 as they are with the gate open
    ldx #GATE_ROWS-1
.gate
    ldy GateRows,x
    lda GateOpenPF2,x
    sta rowPF2,y
    dex
    bpl .gate
    rts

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
    cpx #5
    bcc .look
    bcs .skip               ; all four slots taken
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
