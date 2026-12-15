; kernel macros, used by the kernel and by the vblank code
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
        lda rowItem,x           ; floor slot drawn in this row, 0 = none (slot 0 reads as empty)
        tax
        lda fx,x
        sta nCurX
        lda fid,x
        and #$0F                ; glyph of that item id
        asl
        asl
        asl
        sec
        sbc row8
        sta nIptr
        lda #>ItemGfx
        sbc #0
        sta nIptr+1
    ENDM


    MAC FAR                 ; FAR bank, routine: call it in another bank. Result flags are kept (carry).
        lda #<{2}
        sta farVec
        lda #>{2}
        sta farVec+1
        ldx #{1}
        jsr FARCALL
    ENDM
