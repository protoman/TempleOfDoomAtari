; ==============================================================================
; Bank 2: the inventory and the weapons (selecting, dropping, picking up, using, the shot). Called with FAR from
; Logic in bank 0, which keeps the kernel's budget: this code has all the cycles of the overscan.
; A bank only sees its own ROM, so the little it needs from bank 0 is copied here (PlaySfx2).
; ==============================================================================

PlaySfx2 subroutine         ; A = effect; keeps X (the tables are in this bank too)
    tay
    lda SfxC2,y
    sta AUDC0
    lda SfxF2,y
    sta AUDF0
    lda SfxLen2,y
    sta sfxT
    lda #8
    sta AUDV0
    rts

SfxC2:
    .byte 4, 12, 8, 12, 6, 12, 1
SfxF2:
    .byte 10, 24, 6, 5, 31, 20, 27
SfxLen2:
    .byte 6, 3, 10, 24, 8, 5, 45

SelNext subroutine
    lda #1
    sta cancel
    lda nInv
    beq .ret
    inc sel
    lda sel
    cmp nInv
    bcc .ok
    lda #0
    sta sel
.ok
    lda #SFX_SWAP
    jmp PlaySfx2
.ret
    rts

SelPrev subroutine
    lda #1
    sta cancel
    lda nInv
    beq .ret
    lda sel
    bne .dec
    lda nInv
    sta sel
.dec
    dec sel
    lda #SFX_SWAP
    jmp PlaySfx2
.ret
    rts

RemoveSel subroutine        ; takes the selected slot out of the inventory
    ldx sel
.shift
    lda inv+1,x
    sta inv,x
    inx
    cpx #MAX_INV-1
    bcc .shift
    lda #0
    sta inv+MAX_INV-1
    dec nInv
    lda sel
    cmp nInv
    bcc .ok
    lda nInv
    beq .zero
    sec
    sbc #1
.zero
    sta sel
.ok
    rts

DropItem subroutine         ; hold + down: put the selected item on the floor, where you stand
    lda #1
    sta cancel
    lda nInv
    beq .ret
    jsr FreeSlot
    cpx #0
    beq .full
    stx iter                ; the slot
    lda py
    clc
    adc #PH-4
    lsr
    lsr
    lsr
    cmp #1
    bcs .rowOk
    lda #1
.rowOk
    sta dropR
.try                        ; one floor object per row: the kernel only draws one
    ldx #5
.scan
    cpx iter
    beq .next
    lda fid,x
    beq .next
    lda fr,x
    cmp dropR
    beq .taken
.next
    dex
    bne .scan
    ldx iter
    lda dropR
    sta fr,x
    lda px
    sec
    sbc #BIAS
    bcs .pos
    lda #0
.pos
    bne .nonZero
    lda #1
.nonZero
    sta fx,x
    ldy sel
    lda inv,y
    ora #$80
    sta fid,x
    jsr RemoveSel
    lda #SFX_DROP
    jmp PlaySfx2
.taken
    inc dropR
    lda dropR
    cmp #19
    bcc .try
    lda #1
    sta dropR
    jmp .try
.full
    lda #SFX_NO
    jmp PlaySfx2
.ret
    rts

Pickup subroutine           ; walking onto a floor object: take it, or touch the checkpoint
    ldx #5
.slot
    lda fid,x
    bne .live
    jmp .next
.live
    lda fx,x
    clc
    adc #BIAS
    sta tmp                 ; the glyph's x
    lda fr,x
    asl
    asl
    asl
    sta tmp2                ; and its top line
    lda fid,x
    bpl .touch
    ; Dropped or just saved (bit 7): not live until you have stepped off it.
    lda fid,x
    and #$0F
    cmp #ID_CHECK
    beq .distance           ; only the save point wants more than a step off
    bit CXPPMM              ; a dropped item, or a person: armed again as soon as no pixel of him touches an object
    bpl .rearmNear
    jmp .next
.rearmNear
    jmp .rearm
.distance
    ; The checkpoint wants more: re-arming it as soon as you stepped off made small moves at its edge
    ; save again and again, flashing GAME SAVED. So he has to move well away from it.
    lda px
    sec
    sbc tmp
    clc
    adc #REARM_X
    cmp #REARM_X*2
    bcs .rearm
    lda py
    sec
    sbc tmp2
    clc
    adc #PH-3+REARM_Y
    cmp #PH/2+5+REARM_Y*2
    bcs .rearm
    jmp .next               ; still near it
.rearm
    lda fid,x
    and #$7F
    sta fid,x
.nextJ
    jmp .next
.touch
    bit CXPPMM              ; the TIA: did player 0 and player 1 overlap a pixel in this frame?
    bpl .nextJ
    lda px                  ; which object: the one in reach of the player's box (the hardware said it is
    sec                     ; touching one; this only tells which, so the box may be loose)
    sbc tmp
    clc
    adc #PW-1
    cmp #PW+7
    bcs .nextJ
    ldy #7                  ; reach: the glyph's row of 8 against any of the player's PH lines
    lda fid,x
    and #$0F
    cmp #ID_BARTENDER
    bcc .reach
    cmp #ID_LOWER
    bcs .reach
    ldy #15                 ; a person (and the guard) is two rows tall
.reach
    sty tmp
    lda tmp2
    sec
    sbc py
    clc
    adc tmp
    sta tmp2                ; top line - py + reach
    lda tmp
    clc
    adc #PH
    sta tmp                 ; PH + reach
    lda tmp2
    cmp tmp
    bcs .nextL
    jmp .inY
.nextL
    jmp .next
.inY
    lda fid,x               ; touching it
    and #$0F
    cmp #ID_CHECK
    beq .check
    bcs .notItem
    ldy nInv
    cpy #MAX_INV
    bcs .next
    lda fid,x
    sta inv,y
    inc nInv
    lda #0
    sta fid,x
    lda #SFX_PICK
    jsr PlaySfx2
    jmp .next
.notItem
.person                     ; a dialog: handled at the frame boundary (Overscan), disarmed until he walks away
    sta tmp                 ; talk = the id, and the slot of the object in the high nibble
    txa
    asl
    asl
    asl
    asl
    ora tmp
    sta talk
    lda fid,x
    ora #$80
    sta fid,x
    jmp .next
.check
    lda fid,x
    ora #$80                ; disarmed until you walk away from it
    sta fid,x
    lda #1
    sta saveStep            ; saved at the next frame boundary (Overscan), not in the middle of this frame
.next
    dex
    beq .done
    jmp .slot
.done
    rts

Spend subroutine            ; a single-use item was used: out of the inventory, and back where it came from
    ldx sel
    lda inv,x
    and #$70
    cmp #$70
    beq .rts                ; never used up
    lda inv,x
    and #$0F
    sec
    sbc #1
    asl
    asl
    tay                     ; its row in HomeTab2
    jsr RemoveSel
    lda HomeTab2+1,y
    cmp room
    bne .rts                ; it lives elsewhere: it is there when that room loads
    jsr FreeSlot
    cpx #0
    beq .rts
    lda HomeTab2,y
    ora #$80                ; not pickable until nothing touches him
    sta fid,x
    lda HomeTab2+2,y
    sta fx,x
    lda HomeTab2+3,y
    sta fr,x
.rts
    rts

HomeTab2:
    ITEM_TABLE

UseItem subroutine
    lda nInv
    bne .have
    rts
.have
    ldx sel
    lda inv,x
    and #$0F
    cmp #ID_KEY
    beq .key
    cmp #ID_WHIP
    beq .whip
    cmp #ID_TORCH
    beq .torch
    cmp #ID_REVOLVER
    beq .gun
    lda #SFX_OK
    jmp PlaySfx2
.whip                       ; a short throw, left or right the way he faces, that comes back (a boomerang)
    lda shn
    bne .no                 ; one shot at a time
    ldx #BTN_RIGHT|SH_BOOM
    lda face
    and #8
    beq .throw
    ldx #BTN_LEFT|SH_BOOM
.throw
    lda #SHOT_STEPS_W
    jmp ShotStart
.gun                        ; a long shot the way he last moved, diagonals too
    lda shn
    bne .no
    lda face
    and #$F0
    tax
    bne .aimed
    ldx #BTN_RIGHT          ; he has not moved yet: the way he faces
    lda face
    and #8
    beq .aimed
    ldx #BTN_LEFT
.aimed
    lda #SHOT_STEPS_G
    jmp ShotStart
.torch                      ; single use
    lda torch
    eor #1
    sta torch
    jsr Spend
    lda #SFX_USE
    jmp PlaySfx2
.key
    lda gate
    bne .no
    lda py                  ; has to be at the gate
    cmp #28
    bcs .no
    lda px
    sec
    sbc #52
    cmp #57
    bcs .no
    lda #1
    sta gate                ; the kernel then reads the room's open-gate tables
    jsr Spend               ; one use: the key is gone
    lda #SFX_OK
    jmp PlaySfx2
.no
    lda #SFX_NO
    jmp PlaySfx2

; ---- the shot: missile 0 (see kernel.asm). One at a time. shd: direction bits (BTN_*), SH_BOOM = comes back, SH_BACK = on its way
; back. shn counts the steps it has left (the boomerang then turns, with shn = $FF as a leash). The TIA reports a wall
; (CXM0FB) for the frame just drawn, like the player's; enemies will be hit here too (CXM0P bit 7 = player 1).
ShotStart subroutine        ; X = shd, A = steps: at his hand
    sta shn
    stx shd
    lda px
    clc
    adc #2
    sta shx
    lda shd
    and #BTN_RIGHT
    beq .noR
    lda px
    clc
    adc #PW
    sta shx
.noR
    lda shd
    and #BTN_LEFT
    beq .noL
    lda px
    sec
    sbc #2
    sta shx
.noL
    lda py
    clc
    adc #13
    sta shy
    lda shd
    and #BTN_UP
    beq .noU
    lda py
    sec
    sbc #2
    bcs .upOk
    lda #0
.upOk
    sta shy
.noU
    lda shd
    and #BTN_DOWN
    beq .noD
    lda py
    clc
    adc #PH
    sta shy
.noD
    lda #SFX_USE
    jmp PlaySfx2

ShotTick subroutine
    lda shn
    beq .rts
    ldx #SHOT_SPEED_G
    lda shd
    and #SH_BOOM
    beq .speed
    ldx #SHOT_SPEED_W
.speed
    stx tmp                 ; pixels per frame (tmp is free here, the pattern pointer is set later in the vblank)
    lda shd
    and #SH_BACK
    bne .back
    bit CXM0FB              ; ---- on its way out
    bmi .turn               ; a wall
    lda shd
    and #BTN_RIGHT
    beq .noR
    lda shx
    clc
    adc tmp
    sta shx
.noR
    lda shd
    and #BTN_LEFT
    beq .noL
    lda shx
    sec
    sbc tmp
    sta shx
.noL
    lda shd
    and #BTN_DOWN
    beq .noD
    lda shy
    clc
    adc tmp
    sta shy
.noD
    lda shd
    and #BTN_UP
    beq .noU
    lda shy
    sec
    sbc tmp
    sta shy
.noU
    lda shx                 ; the edges of the screen end it like a wall
    sec
    sbc #8
    cmp #SHOT_MAXX
    bcs .turn
    lda shy
    sec
    sbc #2
    cmp #SHOT_MAXY
    bcs .turn
    dec shn
    bne .rts
.turn                       ; out of range or hit something: a bullet is gone, the boomerang turns back
    lda shd
    and #SH_BOOM
    beq .die
    lda shd
    ora #SH_BACK
    sta shd
    lda #$FF
    sta shn
.rts
    rts
.die
    lda #0
    sta shn
    rts
.back                       ; ---- coming home to his hand, through anything
    dec shn
    beq .die
    lda px
    clc
    adc #2
    cmp shx
    beq .xDone
    bcc .xLeft
    lda shx
    clc
    adc tmp
    sta shx
    jmp .xDone
.xLeft
    lda shx
    sec
    sbc tmp
    sta shx
.xDone
    lda py
    clc
    adc #13
    cmp shy
    beq .yDone
    bcc .yUp
    lda shy
    clc
    adc tmp
    sta shy
    jmp .yDone
.yUp
    lda shy
    sec
    sbc tmp
    sta shy
.yDone
    lda shx                 ; caught: within 3 pixels across and 7 lines up or down of his hand
    sec
    sbc px
    clc
    adc #1
    cmp #7
    bcs .rts
    lda shy
    sec
    sbc py
    sec
    sbc #6
    cmp #15
    bcs .rts
    lda #SFX_PICK
    jsr PlaySfx2
    jmp .die


FreeSlot subroutine         ; X = first free floor slot, 0 if all five are taken
    ldx #1
.look
    lda fid,x
    beq .rts
    inx
    cpx #6
    bcc .look
    ldx #0
.rts
    rts


; ==============================================================================
; The plane (room 1): tiles of 8 x 16, 19 by 9 inside a thin frame. The slots are markers the kernel draws (missile 1 on
; the left, the ball on the right) at the ends of the four corridors; he opens one by walking into it. The boat is in one
; of the eight (npcWho bits 0-2). The guard walks tile by tile, in any direction, and is caught by touching him.
; ==============================================================================
PlaneInit subroutine
    lda #6                  ; both markers of each slot row closed
    ldx #4
.mk
    sta mk,x
    dex
    bne .mk
    stx mk                  ; mk[0] = 0: the rows without a marker read it
    stx gst
    rts

PlaneStep subroutine
    ; ---- the corridors are exactly as tall as he is: when a sideways step is blocked, he is nudged towards the tile rows
    lda blocked
    and #BTN_LEFT|BTN_RIGHT
    beq .slots
    lda py
    and #15
    cmp #8                  ; tile rows start at line 8 + 16 k
    beq .slots
    bcc .nudgeDown
    dec py
    jmp .unblock
.nudgeDown
    inc py
.unblock
    lda blocked             ; and the sideways step is tried again at once
    and #~(BTN_LEFT|BTN_RIGHT)
    sta blocked
.slots
    ; ---- a marker touched? (missile 1 over him: CXM1P bit 7, the ball over him: CXP0FB bit 6.) Which slot row: from py
    lda py
    sec
    sbc #9
    bcc .guard
    lsr
    lsr
    lsr
    lsr
    lsr
    cmp #4
    bcs .guard
    sta tmp                 ; the slot row, 0-3
    tax
    inx                     ; 1-4: its index in mk
    bit CXM1P
    bpl .noLeft
    lda #2
    ldy #0
    jsr .open
.noLeft
    lda CXP0FB
    and #$40
    beq .guard
    lda #4
    ldy #1
    jsr .open
    jmp .guard
.open                       ; A = the marker's bit in mk, X = mk index, Y = 0 left / 1 right
    sta tmp2
    and mk,x
    beq .shut               ; already open
    lda mk,x
    eor tmp2
    sta mk,x                ; it disappears
    lda tmp
    asl
    sta tmp2
    tya
    clc
    adc tmp2                ; the slot, 0-7
    sta tmp2
    lda npcWho
    and #7
    cmp tmp2
    beq .boat
    lda #SFX_NO
    jmp PlaySfx2
.boat
    lda #SFX_OK
    jsr PlaySfx2
    lda npcWho
    ora #NPC_RIGHT         ; the beep plays, then the game moves on (NpcFinish)
    sta npcWho
.shut
    rts

    ; ---- the guard (slot 1): 8 frames per tile; a new direction is picked, from the moment's numbers, whenever he is
    ; on a tile. Left and right are one pixel a frame; up and down hop a whole tile (the object lives in two rows)
    ; and then rest the same 8 frames.
.guard
    lda gst
    and #$0F
    beq .decide
    dec gst
    lda gst
    and #$30
    beq .stepR
    cmp #$10
    bne .rts
    dec fx+1
    rts
.stepR
    inc fx+1
.rts
    rts
.decide
    lda frame
    lsr
    lsr
    lsr
    clc
    adc px
    adc py
    adc fx+1
    adc fr+1
    and #3
    sta tmp                 ; the direction to try first
    lda #4
    sta tmp2                ; four tries
.try
    lda fx+1
    clc
    adc #BIAS-4
    lsr
    lsr
    lsr
    tax                     ; his tile column
    lda fr+1
    sec
    sbc #1
    lsr
    tay                     ; his tile row
    lda tmp
    beq .toR
    cmp #1
    beq .toL
    cmp #2
    beq .toU
    iny
    jmp .test
.toR
    inx
    jmp .test
.toL
    dex
    jmp .test
.toU
    dey
.test
    cpy #9                  ; rows 0-8 (a step above 0 wraps to 255)
    bcs .bad
    cpx #3                  ; columns 3-15: objects cannot be drawn further out
    bcc .bad
    cpx #16
    bcs .bad
    tya
    and #1
    bne .go                 ; a slot row: open
    lda SeatTab,x           ; a seat row: only between the seats
    bne .go
.bad
    lda tmp
    clc
    adc #1
    and #3
    sta tmp
    dec tmp2
    bne .try
    rts
.go
    lda tmp
    asl
    asl
    asl
    asl
    ora #8
    sta gst
    lda tmp
    cmp #2
    bne .notUp
    dec fr+1
    dec fr+1
    rts
.notUp
    cmp #3
    bne .rts
    inc fr+1
    inc fr+1
    rts

SeatTab:                    ; by tile column: the seat rows are open between the seats
    .byte 0, 0, 0, 1, 1, 0, 1, 1, 1, 0, 1, 1, 1, 0, 1, 1

; ==============================================================================
; The maze (room 3): a clearing with four ways out. They have to be taken in the order of mazeSeq, drawn when the room
; is entered. A right one beeps and leads to the next clearing, a wrong one buzzes and leads back to the first.
; ==============================================================================
MAZE_X      = 77
MAZE_Y      = 72

MazeInit subroutine
    lda frame
    eor INTIM
    sta tmp
    asl
    asl
    clc
    adc tmp                 ; times 5, and on: spreads the few bits of the moment over all eight
    adc #$35
    eor frame
    sta mazeSeq
    lda #0
    sta mk
    sta mazeStep
    jmp MazeFirst
MazeCentre subroutine       ; after the beep or the buzz. Right: he comes in on the side opposite to the way he left by
    lda npcWho
    and #NPC_RIGHT
    beq MazeFirst
    lda py                  ; in the middle of that side
    cmp #3
    bcc .fromBelow
    cmp #142
    bcs .fromAbove
    ldx #12
    lda px
    cmp #6
    bcs .side
    ldx #140
.side
    lda #72
    bne .set
.fromBelow
    lda #134
    bne .end
.fromAbove
    lda #8
.end
    ldx #MAZE_X
.set
    stx px
    sta py
    jmp MazePut
MazeFirst subroutine        ; the first clearing: in the middle
    lda #MAZE_X
    sta px
    lda #MAZE_Y
    sta py
MazePut subroutine
    lda px
    sta opx
    lda py
    sta opy
    lda #0
    sta npcWho
    sta blocked
    sta probe
    sta shn
    sta CXCLR
    rts

MazeStep subroutine
    ldx #0                  ; which way out, if any
    lda py
    cmp #3
    bcc .out
    inx
    cmp #142
    bcs .out
    inx
    lda px
    cmp #6
    bcc .out
    inx
    cmp #149
    bcs .out
    rts
.out
    stx tmp
    lda mazeSeq
    ldy mazeStep
    beq .have
.shift
    lsr
    lsr
    dey
    bne .shift
.have
    and #3
    cmp tmp
    bne .wrong
    inc mazeStep
    lda #SFX_OK
    jsr PlaySfx2
    lda #NPC_RIGHT
    sta npcWho              ; the game waits for the beep to end (NpcFinish follows)
    rts
.wrong
    lda #0
    sta mazeStep
    lda #SFX_WRONG
    jsr PlaySfx2
    lda #NPC_WRONG
    sta npcWho
    rts
