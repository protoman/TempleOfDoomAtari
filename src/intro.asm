; ==============================================================================
; The title screen: TEMPLE OF FATE, the player in the middle with a ring of eight item slots around him,
; (c) line, and a tune on both voices. Lives in the dialog bank (called with FAR) and uses its copy of the 48 pixel
; trick for the lines of text. It uses no RAM of its own: iter = position in the tune, dropR = frame in the
; note, frame = frames shown (the game sets all of them again before it uses them).
;
; The ring has 8 slots (RingItems: N NE E SE S SW W NW, item id or 0 = empty). Two players do it all: the
; player in the middle is player 1, the items are drawn by player 0 (and by player 1 where the player is
; not): between the bands they are repositioned, a line each (see IntroRing).
; ==============================================================================

IntroScreen subroutine
.loop
    jsr IntroFrame
    jsr IntroMenu
    inc frame
    lda frame
    cmp #30                 ; a moment before fire counts
    bcc .loop
    bit INPT4
    bmi .loop               ; not pressed
.release
    jsr IntroFrame          ; and wait for it to be let go: held on, it would be a hold in the game
    bit INPT4
    bpl .release
    lda sel
    bmi .chosen
    lda gate                ; the first press brings up the menu, the second one takes it. gate is still unused here:
    ora #$80                ; bank 0 put the option to start on in it (1: there is a save to continue)
    sta sel
    bne .loop
.chosen
    and #1
    sta sel
.leave
    lda #0
    sta AUDV0
    sta AUDV1
    rts

IntroMenu subroutine        ; up and down (sel): NEW GAME / CONTINUE, without a key START / PASSWORD
    lda sel
    bpl .rts
    lda SWCHA
    and #$10
    bne .notUp
    lda #$80
    sta sel
.notUp
    lda SWCHA
    and #$20
    bne .rts
    lda #$81
    sta sel
.rts
    rts

IntroFrame subroutine       ; one whole 262 line frame
    lda #2
    sta VBLANK
    sta VSYNC
    sta WSYNC
    sta WSYNC
    sta WSYNC
    lda #0
    sta VSYNC
    lda #T_VBLANK
    sta TIM64T
    lda #0
    sta GRP0
    sta GRP1
    sta ENAM0
    sta ENAM1
    sta ENABL
    sta REFP0
    sta REFP1
    sta PF0
    sta PF1
    sta PF2
    sta CTRLPF
    sta COLUBK
    sta VDELP0
    sta VDELP1
    jsr IntroMusic
.vblank
    lda INTIM
    bne .vblank
    sta WSYNC
    lda #0
    sta VBLANK              ; picture on
    lda #227
    sta TIM64T
    ldx #18
    jsr DBlank
    lda #COL_TITLE
    jsr DTextColor
    jsr DSetupText
    lda #TX_TITLE1
    jsr IDrawLine
    ldx #4
    jsr DBlank
    lda #TX_TITLE2
    jsr IDrawLine
    ldx #5
    jsr DBlank
    jsr IntroRing
    ldx #5
    jsr DBlank
    lda #COL_COPY
    jsr DTextColor
    jsr DSetupText
    lda sel
    bmi .menu
    lda #TX_COPY1
    jsr IDrawLine
    ldx #3
    jsr DBlank
    lda #TX_COPY2
    jsr IDrawLine
    jmp .wait
.menu
    and #1
    jsr MenuColor
    ldx noKey
    lda FirstLabel,x
    jsr IDrawLine
    ldx #3
    jsr DBlank
    lda sel
    and #1
    eor #1
    jsr MenuColor
    ldx noKey
    lda SecondLabel,x
    jsr IDrawLine
.wait
    lda INTIM
    bne .wait
    sta WSYNC
    sta WSYNC               ; first line below the picture
    lda #2
    sta VBLANK
    lda #T_OVER
    sta TIM64T
.over
    lda INTIM
    bne .over
    sta WSYNC
    rts

FirstLabel:                 ; the menu's two lines, with a key and without
    .byte TX_NEWGAME, TX_START
SecondLabel:
    .byte TX_CONTINUE, TX_PASSWORD

MenuColor subroutine        ; A = 0: this line is the selected one
    cmp #0
    bne .off
    lda #$C8
    jmp DTextColor
.off
    lda #$06
    jmp DTextColor

; ---- the ring. x positions (left edge of an 8 pixel sprite, centre 80): a circle is 1.6 times narrower than tall
; in pixels, so the radius is ~21 pixels across for the 33 lines it has down.
RX_C        = 76
RX_NW       = 61        ; 45 degrees: 15 across
RX_NE       = 91
RX_W        = 55        ; 21 across
RX_E        = 97
RX_PL       = 77        ; the player: 6 pixels wide, left edge
GAP_A       = 5         ; blank lines between the bands
GAP_B       = 5
GAP_C       = 2

IntroRing subroutine
    lda #0
    sta NUSIZ0
    sta NUSIZ1
    sta VDELP0
    sta VDELP1
    lda #COL_RING
    jsr DTextColor
    ; ---- N
    lda #RX_C
    ldx #0
    jsr DTxPosObj
    jsr ApplyHM
    ldx #0
    lda RingItems+0
    jsr GlyphPtr
    ldx #2
    lda #0
    jsr GlyphPtr
    ldx #7
    jsr Rows
    ; ---- NW and NE
    lda #RX_NW
    ldx #0
    jsr DTxPosObj
    lda #RX_NE
    ldx #1
    jsr DTxPosObj
    jsr ApplyHM
    ldx #0
    lda RingItems+7
    jsr GlyphPtr
    ldx #2
    lda RingItems+1
    jsr GlyphPtr
    ldx #7
    jsr Rows
    ldx #GAP_A
    jsr DBlank
    ; ---- the player, with W and E at his sides
    lda #RX_W
    ldx #0
    jsr DTxPosObj
    lda #RX_PL
    ldx #1
    jsr DTxPosObj
    jsr ApplyHM
    ldx #0
    lda #0
    jsr GlyphPtr
    lda #<IntroPlayer
    sta iptr
    lda #>IntroPlayer
    sta iptr+1
    ldx #6                  ; player lines 0-5
    jsr Rows
    ldx #0
    lda RingItems+6
    jsr GlyphPtr
    lda #<(IntroPlayer+6)
    sta iptr
    lda #>(IntroPlayer+6)
    sta iptr+1
    ldx #7                  ; 6-12, with W
    jsr Rows
    lda #RX_E               ; E: player 0 moves over; the player keeps the line he is on (a waist line, so one
    ldx #0                  ; doubled is not seen)
    jsr DTxPosObj
    jsr ApplyHM
    ldx #0
    lda RingItems+2
    jsr GlyphPtr
    lda #<(IntroPlayer+13)
    sta iptr
    lda #>(IntroPlayer+13)
    sta iptr+1
    ldx #7                  ; 13-19, with E
    jsr Rows
    ldx #0
    lda #0
    jsr GlyphPtr
    lda #<(IntroPlayer+20)
    sta iptr
    lda #>(IntroPlayer+20)
    sta iptr+1
    ldx #5                  ; 20-24 (the last is the empty line)
    jsr Rows
    ldx #GAP_B
    jsr DBlank
    ; ---- SW and SE
    lda #RX_NW
    ldx #0
    jsr DTxPosObj
    lda #RX_NE
    ldx #1
    jsr DTxPosObj
    jsr ApplyHM
    ldx #0
    lda RingItems+5
    jsr GlyphPtr
    ldx #2
    lda RingItems+3
    jsr GlyphPtr
    ldx #7
    jsr Rows
    ldx #GAP_C
    jsr DBlank
    ; ---- S
    lda #RX_C
    ldx #0
    jsr DTxPosObj
    jsr ApplyHM
    ldx #0
    lda RingItems+4
    jsr GlyphPtr
    ldx #2
    lda #0
    jsr GlyphPtr
    ldx #7
    jsr Rows
    rts

RingItems:  .byte 5, 0, 1, 0, 4, 0, 2, 0    ; N NE E SE S SW W NW: item ids (1 key, 2 whip, 3 torch, 4 revolver, 5 save point), 0 = empty

GlyphPtr subroutine         ; the glyph of item id A as the pointer at pptr,x (X = 0 or 2)
    asl
    asl
    asl
    clc
    adc #<IntroItems
    sta pptr,x
    lda #>IntroItems
    adc #0
    sta pptr+1,x
    rts

Rows subroutine             ; X lines: player 0 from (pptr), player 1 from (iptr), one byte each per line
    ldy #0
.line
    sta WSYNC
    lda (pptr),y
    sta GRP0
    lda (iptr),y
    sta GRP1
    iny
    dex
    bne .line
    rts

ApplyHM subroutine          ; the fine positions set by the last TxPosObj calls, then cleared again
    sta WSYNC
    sta HMOVE
    ldx #5
.wait
    dex                     ; no HM register may change for 24 cycles after HMOVE
    bne .wait
    sta HMCLR
    rts

; ---- the tune: two voices, one entry per eighth note (13 frames): melody AUDF (pure tone, high) and bass AUDF (lower
; tone), $FF = silent. A melody note repeated in the next entry is held; a different one (or a rest) ends with a
; short gap. C major, a rising fanfare and an answer.
IntroMusic subroutine
    ldy iter
    lda IntroTune,y
    cmp #$FF
    beq .mOff
    sta AUDF0
    lda #4
    sta AUDC0
    lda dropR
    cmp #11
    bcc .mOn
    lda IntroTune+2,y
    cmp IntroTune,y
    bne .mOff
.mOn
    lda #7
    jmp .mSet
.mOff
    lda #0
.mSet
    sta AUDV0
    lda IntroTune+1,y
    cmp #$FF
    beq .bOff
    sta AUDF1
    lda #12
    sta AUDC1
    lda #5
    ldx dropR
    cpx #7
    bcc .bSet
    lda #3                  ; the bass dies away
    jmp .bSet
.bOff
    lda #0
.bSet
    sta AUDV1
    inc dropR
    lda dropR
    cmp #13
    bcc .done
    lda #0
    sta dropR
    iny
    iny
    cpy #64
    bcc .store
    ldy #0
.store
    sty iter
.done
    rts

;            G5 A5 B5 C6 E6 G6 (AUDC 4: F = 19 17 15 14 11 9)   bass C4 G3 F3 (AUDC 12: 19 26 29)
IntroTune:
    .byte 19,19, 17,$FF, 15,26, 14,$FF, 14,19, 14,$FF, $FF,26, 19,$FF
    .byte 17,19, 15,$FF, 14,26, 11,$FF, 11,19, 11,$FF, 11,26, $FF,$FF
    .byte 11,29, 9,$FF,  9,19,  9,$FF,  11,29, 14,$FF, $FF,19, 19,$FF
    .byte 17,26, 15,$FF, 14,26, 14,$FF, 14,19, 14,$FF, $FF,19, $FF,$FF
    .byte 19,19                     ; (the first entry again: the gap test looks one entry ahead)

    include "../gen/intro.inc"

IDrawLine subroutine        ; DrawLine of text.asm, with the title's own strings
    tax
    lda ITxLo,x
    ldy ITxHi,x
    TEXTPTRS
    jmp DDraw2x

ITxLo:  .byte 0, <TxPassword2, <TxStart, 0, 0, <TxTitle1, <TxTitle2, <TxCopy1, <TxCopy2, 0, <TxNewGame, <TxContinue
ITxHi:  .byte 0, >TxPassword2, >TxStart, 0, 0, >TxTitle1, >TxTitle2, >TxCopy1, >TxCopy2, 0, >TxNewGame, >TxContinue
TX_TITLE1   = 5
TX_TITLE2   = 6
TX_COPY1    = 7
TX_COPY2    = 8

    include "../gen/introtext.inc"
