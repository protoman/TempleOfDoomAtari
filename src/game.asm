; ==============================================================================
; Boot, frame loop, game logic.
;
; The button works on release. Hold it and press left/right to change the item, down to
; drop it: that marks the hold as cancelled, so letting go does nothing. A tap uses
; the selected item. While the button is held the player does not walk.
; ==============================================================================

ColdStart subroutine
    sei
    cld
    ldx #0
    txa
.clear
    dex
    txs
    pha
    bne .clear
    lda #0                  ; Stella powers the RIOT up with random registers (real ones are cleared):
    sta SWACNT              ; a console switch line set to "output" reads 0, SELECT looks held and
    sta SWBCNT              ; the save would be thrown away
    lda #GRACE_FRAMES
    sta grace
    FAR 1, SkDetect
    bcc .haveKey
    lda #<MessageFrames     ; the game needs a SaveKey: say so, until RESET
    sta farVec
    lda #>MessageFrames
    sta farVec+1
    lda #MSG_NOKEY
    sta msg
    ldy #0                  ; until RESET
    ldx #1                  ; bank 1
    jsr FARCALL
    jmp ColdStart
.haveKey
    FAR 1, IntroScreen      ; the title, until fire. SELECT held when leaving it starts a new game (LoadGame reads it)
    FAR 1, LoadGame
    bcc .loaded
    jsr NewGame             ; nothing valid in the key, or SELECT held
.loaded
    jsr LoadRoom
    lda px
    sta opx
    lda py
    sta opy                 ; where he is now is the last free spot
    sta CXCLR

MainLoop subroutine
    lda #2
    sta VSYNC
    sta WSYNC
    sta WSYNC
    sta WSYNC
    lda #0
    sta VSYNC
    lda #T_VBLANK
    sta TIM64T
    jsr VBlankWork
.wait
    lda INTIM
    bne .wait
    jmp Kernel

Overscan subroutine         ; entered on the first line below the picture, VBLANK on
    lda #T_OVER
    sta TIM64T
    jsr Logic
.wait
    lda INTIM
    bne .wait
    sta WSYNC               ; VSYNC starts on a line boundary: 3 + 37 + 192 + 30 = 262
    lda saveStep
    beq MainLoop
    FAR 1, SaveGame         ; GAME SAVED screens, back to back with the frames around them
    sta CXCLR               ; their text is not a wall hit
    jmp MainLoop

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
    sta WSYNC
    sta HMOVE
    sta WSYNC
    sta HMCLR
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

; ------------------------------------------------------------------ logic
Logic subroutine
    inc frame
    jsr Collide             ; what the TIA saw of the frame just drawn (moving still holds what was tried)
    lda #0
    sta moving
    jsr ReadInput
    lda grace               ; Stella holds RESET (and SELECT) for a few frames after launch. Taken for a
    beq .armed              ; restart it would start a new game and erase the save, so for the first
    dec grace               ; second RESET is ignored
    jmp .noReset
.armed
    lda SWCHB
    and #1
    bne .noReset
    jmp ColdStart           ; RESET restarts
.noReset
    lda won
    bne .done
    lda buttons
    and #BTN_FIRE
    beq .fireUp
    lda pressed             ; ---- fire held
    and #BTN_FIRE
    beq .held
    lda #0
    sta cancel
.held
    lda pressed
    and #BTN_LEFT
    beq .noLeft
    jsr SelPrev
.noLeft
    lda pressed
    and #BTN_RIGHT
    beq .noRight
    jsr SelNext
.noRight
    lda pressed
    and #BTN_DOWN
    beq .after
    jsr DropItem
    jmp .moved              ; no pickup this frame: the TIA has not seen the dropped item yet
.fireUp
    lda prev                ; ---- released this frame, and nothing else was done with it
    and #BTN_FIRE
    beq .move
    lda cancel
    bne .move
    jsr UseItem
.move
    jsr MovePlayer
.after
    jsr ShotTick
    jsr Pickup
.moved
    lda gate
    beq .done
    lda py
    cmp #8
    bcs .done
    lda #1                  ; out through the opened gate
    sta won
    lda #SFX_OK
    jsr PlaySfx
.done
    jsr BuildRows
    jsr HudPrep
    sta CXCLR               ; both latches (CXP0FB, CXPPMM) were read above; they now collect the next frame
    jmp SfxTick

ReadInput subroutine
    lda buttons
    sta prev
    lda SWCHA
    eor #$FF
    and #$F0
    sta buttons
    bit INPT4
    bmi .noFire
    lda buttons
    ora #BTN_FIRE
    sta buttons
.noFire
    lda prev
    eor #$FF
    and buttons
    sta pressed
    rts

; ---- inventory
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
    jmp PlaySfx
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
    jmp PlaySfx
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
    jmp PlaySfx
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
    jmp PlaySfx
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
    beq .distance
    bit CXPPMM              ; a dropped item: armed again as soon as no pixel of him touches an object
    bmi .next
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
    lda tmp2
    sec
    sbc py
    clc
    adc #7                  ; the glyph's row of 8 against any of the player's PH lines
    cmp #PH+7
    bcs .next
    lda fid,x               ; touching it
    and #$0F
    cmp #ID_CHECK
    beq .check
    ldy nInv
    cpy #MAX_INV
    bcs .next
    lda fid,x
    sta inv,y
    inc nInv
    lda #0
    sta fid,x
    lda #SFX_PICK
    jsr PlaySfx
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
    jmp PlaySfx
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
    jmp PlaySfx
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
    sta gate
    FAR 7, OpenGate
    jsr Spend               ; one use: the key is gone
    lda #SFX_OK
    jmp PlaySfx
.no
    lda #SFX_NO
    jmp PlaySfx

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
    jmp PlaySfx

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
    jsr PlaySfx
    jmp .die

; ---- movement
; Walls are the TIA's job. He moves one pixel on each held axis per frame; the frame is drawn there; the next Logic
; reads CXP0FB (player 0 over playfield, pixel exact) and, if it hit, puts him back where the last free frame had him.
; No wall tables, no probes: a few cycles instead of ~700. Costs: one frame of latency, and when pushing at a wall
; he is drawn one pixel into it for that frame. A single axis that hit stays off until released (so a wall does not
; flicker) and is retried every 16th frame (so he walks into a gap that slid under him, or a gate that opened).
; A DIAGONAL that hit does not say which axis it was, so the next frames try the horizontal part alone, then the
; vertical part alone (`probe`), and only the axis that hit is blocked: he slides along the wall at full speed.
Collide subroutine
    bit CXP0FB
    bpl .free
    lda opx
    sta px
    lda opy
    sta py                  ; back to the last free spot
    lda probe
    bne .probeHit
    lda moving
    and #BTN_UP|BTN_DOWN
    beq .single
    lda moving
    and #BTN_LEFT|BTN_RIGHT
    beq .single
    lda #1                  ; a diagonal hit: which part was it?
    sta probe
    rts
.single
    lda blocked
    ora moving              ; moving = the direction(s) that were tried
    sta blocked
    rts
.probeHit
    lda blocked
    ora moving
    sta blocked
    ldx probe
    lda #2                  ; the horizontal part hit: the vertical one is tried next
    cpx #1
    beq .setProbe
    lda #0                  ; the vertical part hit as well (a corner): done
.setProbe
    sta probe
    rts
.free
    lda px
    sta opx
    lda py
    sta opy
    lda probe
    beq .rts
    cmp #1
    bne .end
    lda buttons             ; the horizontal part alone was free: the vertical one was the wall
    and #BTN_UP|BTN_DOWN
    ora blocked
    sta blocked
.end
    lda #0
    sta probe
.rts
    rts

MovePlayer subroutine
    lda buttons
    and blocked
    sta blocked             ; released: free again
    lda frame
    and #15
    bne .try
    sta blocked             ; every 16th frame everything gets another go
.try
    lda buttons
    eor blocked             ; blocked is a subset of buttons: what is held and not blocked
    and #$F0
    bne .some
    sta probe
    rts
.some
    sta tmp
    lda probe
    beq .all
    cmp #1
    bne .vert
    lda tmp                 ; probing: the horizontal part alone ...
    and #BTN_LEFT|BTN_RIGHT
    bne .pick
    beq .all
.vert
    lda tmp                 ; ... then the vertical part alone
    and #BTN_UP|BTN_DOWN
    bne .pick
.all
    lda tmp
.pick
    sta moving
    and #BTN_RIGHT
    beq .noRight
    lda #0
    sta face
    inc px
    jmp .vertical
.noRight
    lda moving
    and #BTN_LEFT
    beq .vertical
    lda #8
    sta face
    dec px
.vertical
    lda moving
    and #BTN_UP
    beq .down
    lda py
    bne .up
    lda moving
    and #~BTN_UP
    sta moving              ; top of the screen
    jmp .step
.up
    dec py
    jmp .step
.down
    lda moving
    and #BTN_DOWN
    beq .step
    inc py
.step
    lda moving              ; face: bit 3 mirrors the sprite; the high nibble keeps the last direction he moved
    and #$F0                ; (standing still keeps it)
    beq .keep
    sta tmp
    lda face
    and #$0F
    ora tmp
    sta face
.keep
.rts
    rts

; ---- tables the kernel reads
BuildRows subroutine
    ldx #20
    lda #0
.clear
    sta rowItem,x
    dex
    bpl .clear
    ldx #5
.slot
    lda fid,x
    beq .next
    ldy fr,x
    txa
    sta rowItem,y
.next
    dex
    bne .slot
    rts

HudPrep subroutine
    ldx #0
.icon
    txa
    asl
    tay
    lda inv,x
    and #$0F
    asl
    asl
    asl
    sta icon,y
    lda #>Icons
    sta icon+1,y
    inx
    cpx #MAX_INV
    bcc .icon
    lda nInv
    beq .none
    lda sel                 ; the ball goes under the selected glyph (glyphs 2-5 of the six)
    asl
    asl
    asl
    clc
    adc #HUD_X+16+CURADJ
    bne .setX
.none
    lda #0
.setX
    sta ulX
.colour
    lda buttons
    and #BTN_FIRE
    beq .idle
    lda cancel
    bne .cancelled
    lda #COL_ARMED
    bne .set
.cancelled
    lda #COL_CANCEL
    bne .set
.idle
    lda #COL_SEL
.set
    sta ulCol
    rts

; ---- sound
PlaySfx subroutine          ; A = effect; keeps X
    tay
    lda SfxC,y
    sta AUDC0
    lda SfxF,y
    sta AUDF0
    lda SfxLen,y
    sta sfxT
    lda #8
    sta AUDV0
    rts

SfxTick subroutine
    lda sfxT
    beq .off
    dec sfxT
    rts
.off
    lda #0
    sta AUDV0
    rts

NewGame subroutine          ; defaults into RAM and into the key. Bank 0 drives, banks 1 and 7 do the parts.
    FAR 1, NewResetRam
    lda #1
    sta iter
.item
    FAR 7, CopyDefault
    FAR 1, PutEntry
    inc iter
    lda iter
    cmp #N_ITEMS+1
    bcc .item
    FAR 1, NewSave
    rts

LoadRoom subroutine         ; walls, fixed objects and the world items of room `room`
    FAR 7, LoadWalls
    lda #0
    ldx #5
.clear
    sta fid,x
    dex
    bne .clear
    FAR 7, LoadStatic
    FAR 1, LoadItems
    rts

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

