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
    FAR 1, SkDetect         ; C=1: no SaveKey. The game is the same, with passwords instead of saves
    lda #0
    rol
    sta noKey
    FAR 1, IntroScreen      ; the title, until fire. Without a key it has a menu: sel = 0 start, 1 password
    lda noKey
    beq .haveKey
    lda sel
    beq .new
    FAR 1, PasswordEntry    ; room and inventory from the password. C=1: back to the title
    bcc .password
    jmp ColdStart
.password
    jsr EnterAt
    jmp MainLoop
.haveKey
    FAR 1, LoadGame         ; SELECT held when leaving the title starts a new game (LoadGame reads it)
    bcc .loaded
.new
    jsr NewGame             ; no key, nothing valid in the key, or SELECT held
.loaded
    jsr LoadRoom
    lda px
    sta opx
    lda py
    sta opy                 ; where he is now is the last free spot
    sta CXCLR

MainLoop subroutine
    lda room
    cmp #ROOM_RIVER
    bne .frame
    lda saveStep
    bne .frame              ; getting here is saved first
    jmp RiverRoom
.frame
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
    lda talk
    beq .noTalk
    lda npcWho
    and #NPC_PENDING
    beq .talk
    lda #0                  ; a beep is still playing: nobody else talks
    sta talk
    beq .noTalk
.talk
    jsr NpcTalk
.noTalk
    lda saveStep
    beq .noSave
    lda noKey
    beq .save
    FAR 1, PasswordShow     ; returns below the picture of its last frame: that frame is finished like a game frame
    sta CXCLR
    jmp Overscan
.save
    FAR 1, SaveGame         ; GAME SAVED screens, back to back with the frames around them
    sta CXCLR               ; their text is not a wall hit
    jmp MainLoop
.noSave
    lda npcWho
    and #NPC_PENDING        ; the answer was given: the beep plays to its end, and then the screen changes
    beq .next
    lda sfxT
    bne .next
    jsr NpcFinish
.next
    jmp MainLoop

RiverRoom subroutine        ; the river runs its own frames until it is won or RESET
    FAR 3, River
    bcc .won
    jmp ColdStart
.won
    lda #NPC_RIGHT
    sta npcWho
    jsr NpcFinish           ; the next room, saved
    jsr BuildRows
    jsr HudPrep
    sta CXCLR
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
    lda npcWho
    and #NPC_PENDING        ; the beep or the buzz of an answer is playing: the game is paused until it has ended
    bne .paused
    lda won
    beq .play
.paused
    jmp .done
.play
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
    FAR 2, SelPrev
.noLeft
    lda pressed
    and #BTN_RIGHT
    beq .noRight
    FAR 2, SelNext
.noRight
    lda pressed
    and #BTN_DOWN
    beq .after
    FAR 2, DropItem
    jmp .moved              ; no pickup this frame: the TIA has not seen the dropped item yet
.fireUp
    lda prev                ; ---- released this frame, and nothing else was done with it
    and #BTN_FIRE
    beq .move
    lda cancel
    bne .move
    FAR 2, UseItem
.move
    jsr MovePlayer
.after
    FAR 2, ShotTick
    FAR 2, Pickup
    lda room
    cmp #ROOM_PLANE
    bne .moved
    FAR 2, PlaneStep
    jmp .after2
.moved
    cmp #ROOM_MAZE
    bne .after2
    FAR 2, MazeStep
.after2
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
    lda #ID_LOWER           ; the spare slots: the same glyph, x 0, one of them in the lit colour
    sta fid+SLOT_LOW
    ora #LIT
    sta fid+SLOT_LOW+1
    ldx #5
.slot
    lda fid,x
    beq .next
    ldy fr,x
    txa
    sta rowItem,y
    lda fid,x
    and #$0F
    cmp #ID_BARTENDER
    bcc .next               ; an item or the save point: one row
    cmp #ID_LOWER
    bcs .next               ; a slot of the plane: one row
    iny                     ; a person: the lower half is another object, on the row below, with x = 0: it is
    lda fid,x               ; drawn where the upper half put player 1. One of two spare slots, by colour
    and #LIT
    beq .normal
    lda #SLOT_LOW+1
    bne .low
.normal
    lda #SLOT_LOW
.low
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

; ---- the nightclub. Talk to the bartender: he says who the seller is (that person's colour changes). Talk to the
; seller: a beep, and the plane. Talk to anybody else: buzz, GAME OVER, back to the title.
NpcTalk subroutine          ; `talk` = the id of what was touched, and its slot in the high nibble
    lda talk
    sta tmp2
    ldx #0
    stx talk
    and #$0F
    cmp #ID_BARTENDER
    beq .bartender
    cmp #ID_GUARD
    beq .caught
    sec
    sbc #ID_PATRON
    and #3                  ; patron 0-3
    sta tmp
    lda npcWho
    and #3
    cmp tmp
    beq .right
.caught                     ; ---- wrong patron, or the guard: the buzz (NpcFinish follows when it has ended)
    lda #SFX_WRONG
    jsr PlaySfx
    lda npcWho
    ora #NPC_WRONG
    sta npcWho
    rts
.right                      ; ---- right: the beep (NpcFinish then changes the room once it has ended)
    lda #SFX_OK
    jsr PlaySfx
    lda npcWho
    ora #NPC_RIGHT
    sta npcWho
    rts
.bartender                  ; ---- "THIS IS THE SELLER", and the seller changes colour
    lda #MSG_SELLER
    sta msg
    FAR 1, MessageWaitFire
    lda #0
    sta AUDV0
    lda npcWho
    ora #$80
    sta npcWho
    and #3
    clc
    adc #ID_PATRON
    sta tmp                 ; his id
    ldx #5
.find
    lda fid,x
    and #$0F
    cmp tmp
    bne .nextSlot
    lda fid,x
    ora #LIT                ; the same glyph in another colour
    sta fid,x
.nextSlot
    dex
    bne .find
    sta CXCLR
    rts

NpcFinish subroutine        ; the beep or the buzz is over
    lda room
    cmp #ROOM_MAZE
    bne .notMaze
    lda mazeStep
    cmp #4
    beq .advance            ; four right in a row: out of the forest
    FAR 2, MazeCentre       ; otherwise the next clearing, or the first one again
    rts
.notMaze
    lda npcWho
    and #NPC_WRONG
    beq .advance
    lda room
    bne .restart            ; caught by the guard: the room starts again
    lda #MSG_OVER           ; the nightclub: GAME OVER, until fire, and back to the title
    sta msg
    FAR 1, MessageWaitFire
    lda #0
    sta AUDV0
    pla                     ; not to the frame that called us
    pla
    jmp ColdStart
.restart
    jmp EnterAt
.advance                    ; the right person, the boat: the next room, and the game is saved there
    inc room
    jsr EnterAt
    lda #1
    sta saveStep
    rts

EnterAt subroutine          ; the player at the start of room `room`
    lda #76
    ldx room
    cpx #ROOM_PLANE
    bne .startX
    lda #29                 ; the plane: tile 3 of the bottom row (the middle one is a seat)
.startX
    sta px
    sta opx
    lda #152-PH
    sta py
    sta opy
    lda #0
    sta shn
    sta blocked
    sta probe
    jsr LoadRoom
    sta CXCLR
    rts

NewGame subroutine          ; defaults into RAM and into the key. Bank 0 drives, banks 1 and 7 do the parts.
    FAR 1, NewResetRam
    lda noKey
    bne .rts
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
.rts
    rts

LoadRoom subroutine         ; fixed objects and the world items of room `room` (the walls are tables the kernel reads)
    lda #0
    ldx #5
.clear
    sta fid,x
    dex
    bne .clear
    FAR 7, LoadStatic
    FAR 1, LoadItems
    lda frame               ; who the seller is, which slot has the boat: decided by nothing but the moment
    and #7
    sta npcWho              ; (bits 0-2: the seller / the slot with the boat, 5-6: an answer is playing, 7: the seller was pointed out)
    lda room
    cmp #ROOM_PLANE
    bne .noPlane
    FAR 2, PlaneInit
.noPlane
    lda room
    cmp #ROOM_MAZE
    bne .noMaze
    FAR 2, MazeInit
.noMaze
    rts


