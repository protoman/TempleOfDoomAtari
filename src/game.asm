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
    lda #>Icons
    ldx #1
.hi
    sta icon,x
    inx
    inx
    cpx #MAX_INV*2+1
    bcc .hi
    ldx #19
.pf
    lda RoomPF2,x
    sta rowPF2,x
    dex
    bpl .pf
    ldx #4
.items
    lda ItemInitX,x
    sta itemX,x
    lda ItemInitRow,x
    sta itemRow,x
    dex
    bpl .items
    lda #76
    sta px
    lda #152-PH
    sta py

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
    jmp MainLoop

; ------------------------------------------------------------------ vertical blank
VBlankWork subroutine
    ldx torch
    lda ColPF,x
    sta COLUPF
    lda ColBG,x
    sta COLUBK
    lda flash
    beq .noFlash
    dec flash
    lda #$0E
    sta COLUBK
.noFlash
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
    sta NUSIZ0
    sta NUSIZ1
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
    ldx #0                  ; else walk A / walk B every 8 steps
    lda anim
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
    lda px
    ldx face
    beq .right
    sec
    sbc #8-PW               ; mirrored: the sprite's empty columns are on its left now
.right
    ldx #0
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
    rts

; ------------------------------------------------------------------ logic
Logic subroutine
    inc frame
    lda #0
    sta moving
    jsr ReadInput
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
    jmp .after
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
    jsr Pickup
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
    ldx sel
    lda inv,x
    sta dropK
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
.try                        ; one floor item per row: the kernel only draws one
    ldx #4
.scan
    cpx dropK
    beq .next
    lda itemSt,x
    and #1
    bne .next
    lda itemRow,x
    cmp dropR
    beq .taken
.next
    dex
    bne .scan
    ldx dropK
    lda dropR
    sta itemRow,x
    lda px
    sec
    sbc #BIAS
    bcs .pos
    lda #0
.pos
    bne .nonZero
    lda #1
.nonZero
    sta itemX,x
    lda #2
    sta itemSt,x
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
.ret
    rts

Pickup subroutine
    ldx #4
.item
    lda itemSt,x
    and #1
    bne .next               ; carried or used up
    lda itemX,x
    clc
    adc #BIAS
    sta tmp
    lda px
    sec
    sbc tmp
    clc
    adc #PW-1               ; the player's PW pixels against the glyph's 8
    cmp #PW+7
    bcs .away
    lda itemRow,x
    asl
    asl
    asl
    sta tmp
    lda py
    sec
    sbc tmp
    clc
    adc #PH-3               ; feet only: the lower half of the player against the glyph's
    cmp #PH/2+5             ; lines 2-7
    bcs .away
    lda itemSt,x            ; touching it
    bne .next               ; one we dropped: not until we step away
    lda nInv
    cmp #MAX_INV
    bcs .next
    ldy nInv
    txa
    sta inv,y
    inc nInv
    lda #1
    sta itemSt,x
    lda #SFX_PICK
    jsr PlaySfx
    jmp .next
.away
    lda itemSt,x
    beq .next
    lda #0                  ; a dropped item we have left behind
    sta itemSt,x
.next
    dex
    bne .item
    rts

UseItem subroutine
    lda nInv
    beq .no
    ldx sel
    lda inv,x
    cmp #1
    beq .key
    cmp #2
    beq .whip
    cmp #3
    beq .torch
    lda #SFX_OK             ; the gem does nothing yet
    jmp PlaySfx
.whip
    lda #6
    sta flash
    lda #SFX_USE
    jmp PlaySfx
.torch
    lda torch
    eor #1
    sta torch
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
    ldx #2
.open
    ldy GateRows,x
    lda GateOpenPF2,x
    sta rowPF2,y
    dex
    bpl .open
    lda #3
    sta itemSt+1
    jsr RemoveSel
    lda #SFX_OK
    jmp PlaySfx
.no
    lda #SFX_NO
    jmp PlaySfx

; ---- movement
MovePlayer subroutine
    lda buttons
    and #BTN_RIGHT
    beq .noRight
    lda #0
    sta face
    lda px
    clc
    adc #1
    ldy py
    jsr CanStand
    bne .noRight
    inc px
    inc anim
    inc moving
.noRight
    lda buttons
    and #BTN_LEFT
    beq .noLeft
    lda #8
    sta face
    lda px
    sec
    sbc #1
    ldy py
    jsr CanStand
    bne .noLeft
    dec px
    inc anim
    inc moving
.noLeft
    lda buttons
    and #BTN_UP
    beq .noUp
    lda py
    beq .noUp
    tay
    dey
    lda px
    jsr CanStand
    bne .noUp
    dec py
    inc anim
    inc moving
.noUp
    lda buttons
    and #BTN_DOWN
    beq .noDown
    ldy py
    iny
    lda px
    jsr CanStand
    bne .noDown
    inc py
    inc anim
    inc moving
.noDown
    rts

CanStand subroutine         ; A = x, Y = y: Z set if the 8 x PH sprite fits there
    sta cx                  ; probes on both sides at four heights (ProbeDY)
    sty cy
    lda #3
    sta tmp2
.next
    ldx tmp2
    lda cy
    clc
    adc ProbeDY,x
    tay
    lda cx
    jsr Solid
    bne .rts
    ldx tmp2
    lda cy
    clc
    adc ProbeDY,x
    tay
    lda cx
    clc
    adc #PW-1
    jsr Solid
    bne .rts
    dec tmp2
    bpl .next
    lda #0
.rts
    rts

Solid subroutine            ; A = x, Y = y pixel: Z clear if that is wall
    lsr
    lsr                     ; column 0..39
    cmp #20
    bcc .left
    sta tmp
    lda #39
    sec
    sbc tmp                 ; the right half is the mirror of the left
.left
    sta tmp
    tya
    lsr
    lsr
    lsr
    tax                     ; row
    ldy tmp
    lda ColMask,y
    cpy #4
    bcc .pf0
    cpy #12
    bcc .pf1
    and rowPF2,x
    rts
.pf0
    and RoomPF0,x
    rts
.pf1
    and RoomPF1,x
    rts

; ---- tables the kernel reads
BuildRows subroutine
    ldx #20
    lda #0
.clear
    sta rowItem,x
    dex
    bpl .clear
    ldx #4
.item
    lda itemSt,x
    and #1
    bne .next
    ldy itemRow,x
    txa
    sta rowItem,y
.next
    dex
    bne .item
    rts

HudPrep subroutine
    ldx #0
.icon
    txa
    asl
    tay
    lda inv,x
    asl
    asl
    asl
    sta icon,y
    inx
    cpx #MAX_INV
    bcc .icon
    lda nInv
    beq .none
    ldx sel
    lda UlPF2,x
    sta ulPF2
    lda UlPF0,x
    sta ulPF0
    jmp .colour
.none
    lda #0
    sta ulPF2
    sta ulPF0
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
