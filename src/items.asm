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
    bcc .next               ; still near it
.rearm
    lda fid,x
    and #$7F
    sta fid,x
    jmp .next
.touch
    bit CXPPMM              ; the TIA: did player 0 and player 1 overlap a pixel in this frame?
    bpl .next
    lda px                  ; which object: the one in reach of the player's box (the hardware said it is
    sec                     ; touching one; this only tells which, so the box may be loose)
    sbc tmp
    clc
    adc #PW-1
    cmp #PW+7
    bcs .next
    ldy #7                  ; reach: the glyph's row of 8 against any of the player's PH lines
    lda fid,x
    and #$0F
    cmp #ID_BARTENDER
    bcc .reach
    ldy #15                 ; a person is two rows tall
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
    bcs .person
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
.person                     ; a dialog: handled at the frame boundary (Overscan), disarmed until he walks away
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

Spend subroutine            ; one use of the selected item; the last one takes it out of the inventory
    ldx sel
    lda inv,x
    and #$70
    cmp #$70
    beq .rts                ; no limit
    lda inv,x
    sec
    sbc #$10
    sta inv,x
    and #$70
    bne .rts
    jmp RemoveSel
.rts
    rts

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
.torch                      ; three uses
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
