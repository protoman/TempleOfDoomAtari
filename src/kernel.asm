; ==============================================================================
; Display. 192 lines:
;   1       first picture line (VBLANK goes off in it)
;   160     the room, 20 rows of 8 lines, 40 column reflected playfield
;   31      HUD: separator, four item icons (48 pixel sprite, two glyphs empty), underline
;
; Room lines: P0 is the player, P1 the floor items. Both gfx values for a line are fetched
; on the line before and written right after WSYNC (before cycle 22), so a line never
; shows half of one value. Y is the screen line, the pointers are offset so Y indexes them.
;   A = player gfx, X = item gfx for the line about to start, Y = its line.
;
; A row with a floor item uses its line 1 to position P1 (the divide by 15 loop) and
; line 2 to apply HMOVE. Glyphs have two empty lines on top for that. HMOVE blanks the
; first 8 pixels of line 2, you can see a notch in the left wall there.
; ==============================================================================

    MAC PREFETCH
        iny
        lda (iptr),y
        tax
        lda (pptr),y
    ENDM

    MAC PLAIN
        sta WSYNC
        sta GRP0
        stx GRP1
        PREFETCH
    ENDM

    MAC PREP                ; item pointer and x of the row named by row/row8 -> nIptr, nCurX
        ldx row
        lda rowItem,x
        tax
        lda itemX,x
        sta nCurX
        lda ItemOff,x
        sec
        sbc row8
        sta nIptr
        lda #>ItemGfx
        sbc #0
        sta nIptr+1
    ENDM

Kernel subroutine
    sta WSYNC               ; picture line 0
    lda #0
    sta VBLANK
    ldy #0
    lda (iptr),y
    tax
    lda (pptr),y

RowStart                    ; ---- line 0: new row
    sta WSYNC
    sta GRP0
    stx GRP1
    ldx row
    lda RoomPF0,x
    sta PF0
    lda RoomPF1,x
    sta PF1
    lda rowPF2,x
    sta PF2
    iny
    lda (iptr),y
    tax
    lda curX
    beq .plain
    lda (pptr),y
    jmp ItemPath
.plain
    lda (pptr),y
    PLAIN                   ; line 1
    PLAIN                   ; line 2
Line3
    sta WSYNC
    sta GRP0
    stx GRP1
    inc row
    lda row8
    clc
    adc #8
    sta row8
    PREFETCH
    sta WSYNC               ; line 4
    sta GRP0
    stx GRP1
    PREP
    PREFETCH
    PLAIN                   ; line 5
    PLAIN                   ; line 6
    sta WSYNC               ; line 7
    sta GRP0
    stx GRP1
    lda nIptr
    sta iptr
    lda nIptr+1
    sta iptr+1
    lda nCurX
    sta curX
    lda row
    cmp #20
    beq .hud
    PREFETCH
    jmp RowStart

; ------------------------------------------------------------------ HUD
.hud
    sta WSYNC               ; H0: separator
    lda #0
    sta GRP0
    sta GRP1
    sta CTRLPF
    sta COLUBK
    lda #COL_SEP
    sta COLUPF
    lda #$FF
    sta PF0
    sta PF1
    sta PF2
    lda #3                  ; three copies, close: with both players, six 8 pixel glyphs
    sta NUSIZ0
    sta NUSIZ1
    lda #1
    sta VDELP0
    sta VDELP1
    lda #COL_HUD
    sta COLUP0
    sta COLUP1
    sta WSYNC               ; H1
    sta WSYNC               ; H2
    lda #0
    sta PF0
    sta PF1
    sta PF2
    lda #HUD_X
    ldx #0
    jsr PosObj              ; H3
    lda #HUD_X+8
    ldx #1
    jsr PosObj              ; H4
    sta WSYNC               ; H5
    sta HMOVE
    sta WSYNC               ; H6
    sta HMCLR
    sta WSYNC               ; H7
    sta WSYNC               ; H8
    sta WSYNC               ; H9
    lda #7
    sta hrow
.glyph                      ; H10-H17. The classic 48 pixel loop; glyphs 0 and 1 are empty and the
    ldy hrow                ; inventory is glyphs 2-5, centred. The writes at cycles 42/45/48/51
    lda #0                  ; are what place each glyph, so the padding keeps them there.
    sta GRP0
    sta WSYNC
    sta GRP1
    lda (icon),y
    sta GRP0
    lda (icon+6),y
    sta tmp
    lda (icon+4),y
    tax
    lda (icon+2),y
    ldy tmp
    nop
    bit tmp
    sta GRP1
    stx GRP0
    sty GRP1
    sty GRP0
    dec hrow
    bpl .glyph
    sta WSYNC               ; H18
    lda #0
    sta GRP0
    sta GRP1
    sta GRP0
    sta VDELP0
    sta VDELP1
    sta NUSIZ0
    sta NUSIZ1
    lda ulCol
    sta COLUPF
    ldx #3
.under                      ; H19-H21. Left half: PF2 bits are slots 0-3. Right half: PF0 is
    sta WSYNC               ; slots 4-5. PF0 is written after its left copy was drawn and
    lda ulPF2               ; cleared after its right one, PF2 after its left one.
    sta PF2
    lda ulPF0
    REPEAT 13
        nop
    REPEND
    sta PF0
    lda #0
    REPEAT 7
        nop
    REPEND
    sta PF2
    sta PF0
    dex
    bne .under
    ldx #9
.blank
    sta WSYNC               ; H22-H30
    dex
    bne .blank
    sta WSYNC               ; first line below the picture
    lda #2
    sta VBLANK
    jmp Overscan

; ------------------------------------------------------------------ positioning
; Each of these loops must not cross a page: a taken branch across one costs a cycle.
    align 256
ItemPath                    ; lines 1 and 2 of a row with an item; A, X, Y as at the end of line 0
    sta WSYNC
    sta GRP0
    stx GRP1
    lda curX
    sec
.div
    sbc #15
    bcs .div
    eor #7
    asl
    asl
    asl
    asl
    sta HMP1
    sta RESP1
    sta WSYNC
    sta HMOVE
    iny
    lda (pptr),y
    sta GRP0
    lda (iptr),y
    sta GRP1
    PREFETCH
    jmp Line3

PosObj subroutine           ; A = x, X = 0 (P0) or 1 (P1); takes the rest of the line
    sec
    sbc #POSADJ             ; sta RESP0,x is a cycle slower than the strobes in ItemPath
    sta WSYNC
    sec
.div
    sbc #15
    bcs .div
    eor #7
    asl
    asl
    asl
    asl
    sta HMP0,x
    sta RESP0,x
    rts
