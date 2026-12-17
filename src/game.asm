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
    bne .title
    FAR 1, SkHasSave        ; with a save in the key, the menu starts on CONTINUE (gate carries that to the title)
    lda #0
    rol
    eor #1
    sta gate
.title
    FAR 1, IntroScreen      ; the title, until fire, then its menu: sel = 0 new game / start, 1 continue / password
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
    lda sel
    beq .new
    lda #0
    sta sel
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
    FAR DISPLAY_BANK, Display   ; vblank setup and the whole picture
    jmp OverscanTimed

Overscan subroutine         ; entered on the first line below the picture, VBLANK on
    lda #T_OVER
    sta TIM64T
OverscanTimed               ; (the display has started the timer itself)
    jsr Logic
.wait
    lda INTIM
    bne .wait
    sta WSYNC               ; VSYNC starts on a line boundary: 3 + 37 + 192 + 30 = 262
    lda talk
    beq .noTalk
    bpl .someone
    and #$7F                ; through an exit: first the key hears what he did with the coin, as the room he left ...
    ldy room
    sta room
    sty talk
    lda #1
    sta iter
.flush
    FAR 1, FlushItem
    inc iter
    lda iter
    cmp #N_ITEMS+1
    bcc .flush
    lda talk                ; ... then the new room
    sta room
    lda #0
    sta talk
    jsr LoadRoom
    sta CXCLR
    jmp .noTalk
.someone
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
    bne .notMazeStep
    FAR 2, MazeStep
    jmp .after2
.notMazeStep
    cmp #ROOM_NIGHTCLUB
    bne .zones
    FAR 2, Walkers
    jmp .after2
.zones
    sec
    sbc #ROOM_VILLAGE
    cmp #16                 ; the village and the forest
    bcs .after2
    lda room
    pha
    FAR 2, VillageStep
    pla
    cmp room
    beq .after2
    ora #$80                ; he walked through an exit: the room is loaded at the frame boundary (Overscan), where
    sta talk                ; the stack is empty. talk = $80 | the room he left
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
    jsr FluteTick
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
    lda room
    sec
    sbc #ROOM_VILLAGE
    cmp #16
    lda CXP0FB
    bcc .withBall           ; in the village the ball is a wall too (it plugs a closed exit)
    and #$80
.withBall
    and #$C0
    beq .free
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
    lda face
    and #$F7
    sta face
    inc px
    jmp .vertical
.noRight
    lda moving
    and #BTN_LEFT
    beq .vertical
    lda face
    ora #8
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
    ldx #0                  ; the two spare slots, x 0: what the lower halves in this room look like, plain and lit
    lda room
    sec
    sbc #ROOM_STORE
    cmp #3
    bcs .notThree
    tax
    inx
    bne .legs
.notThree
    lda room
    cmp #ROOM_VILLAGE
    beq .hole
    cmp #ROOM_FOREST1
    bne .legs
.hole
    ldx #4
.legs
    lda LowerA,x
    sta fid+SLOT_LOW
    lda LowerB,x
    sta fid+SLOT_LOW+1
    ldx #N_SLOTS
.slot
    lda fid,x
    beq .next
    ldy fr,x
    txa
    sta rowItem,y
    lda fid,x
    and #$1F
    cmp #ID_BARTENDER
    bcc .next               ; an item, the save point, the bonfire: one row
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

LowerA:                     ; anywhere, the store, the cemetery, the square, the two rooms with the passage
    .byte ID_LOWER, ID_BIGWHIP_LO, ID_GHOST_LO, ID_LOWER, ID_LOWER
LowerB:
    .byte ID_LOWER|LIT, ID_BIGFLUTE_LO|LIT, ID_GHOST_LO|LIT, ID_STATUE_LO|LIT, ID_HOLE_LO|LIT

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
; The flute, on voice 1 while bit 0 of `face` is on: 32 notes of 16 frames. The place in the tune is the frame counter,
; with bit 1 of `face` on top of it for the second half.
FluteTick subroutine
    lda face
    lsr
    bcc .off
    ldx #MAX_INV-1
.have
    lda inv,x
    and #$0F
    cmp #ID_FLUTE
    beq .play
    dex
    bpl .have
    lda face                ; he has put it down
    and #$FE
    sta face
.off
    lda #0
    sta AUDV1
    rts
.play
    lda frame
    bne .note
    lda face                ; the counter came round: the other half of the tune
    eor #2
    sta face
.note
    lda face
    and #2
    asl
    asl
    asl
    sta tmp
    lda frame
    lsr
    lsr
    lsr
    lsr
    ora tmp
    tax
    lda FluteTune,x
    cmp #$FF
    beq .off                ; a breath
    ldx #4
    cmp #$80
    bcc .voice
    ldx #12
.voice
    stx AUDC1
    and #$1F
    sta AUDF1
    lda frame               ; the reed's wobble
    and #4
    clc
    adc #3
    sta AUDV1
    rts

; Phrygian dominant, on the notes the TIA has in tune. Bits 0-4 AUDF, bit 7: AUDC 12 instead of 4, $FF: silence.
FN0 = $1F
FN1 = $89
FN2 = $18
FN3 = $17
FN4 = $86
FN5 = $13
FN6 = $11
FN7 = $0F
FluteTune:
    .byte FN4, FN4, FN3, FN2, FN3, FN4, FN5, FN4
    .byte FN3, FN2, FN1, FN2, FN0, FN0, FN0, $FF
    .byte FN4, FN5, FN6, FN7, FN6, FN5, FN4, FN5
    .byte FN3, FN2, FN1, FN2, FN1, FN0, FN0, $FF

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
    lda room
    sec
    sbc #ROOM_VILLAGE
    cmp #8
    bcs .club
    asl                     ; room * 6 + slot - 1: what this person says
    sta tmp
    asl
    clc
    adc tmp
    sta tmp
    lda talk
    clc
    adc tmp
    tax
    lda VilTalk-1,x
    beq .silent
    sta msg
    FAR DIALOG_BANK, DialogShow
    lda msg
    cmp #DLG_MAYOR
    bne .said
    inc msg                 ; he has a second page
    FAR DIALOG_BANK, DialogShow
.said
    lda #0
    sta AUDV0
    FAR 2, CoinTalk
    bcc .noCoin
    FAR 1, CoinElsewhere
    bcs .noCoin
    FAR 2, CoinSpawn
.noCoin
    sta CXCLR
.silent
    lda #0
    sta talk
    rts
.club
    ldx talk
    lda #0
    sta talk
    lda fid,x
    and #$1F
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
    lda #DLG_SELLER
    sta msg
    FAR DIALOG_BANK, DialogShow
    lda #0
    sta AUDV0
    lda npcWho
    ora #$80
    sta npcWho
    and #3
    clc
    adc #ID_PATRON
    sta tmp                 ; his id
    ldx #N_SLOTS
.find
    lda fid,x
    and #$1F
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

VilTalk:                    ; the village: 6 slots per room
    ds 6, 0
    .byte DLG_CURSE_TOWN, DLG_FORGET, DLG_DAMN, DLG_FORGET, DLG_DAMN, 0
    .byte DLG_PRIEST, DLG_PRAY, DLG_REPENT, DLG_PRAY, DLG_REPENT, DLG_PRAY
    .byte 0, DLG_COZY, DLG_AFRAID, DLG_COZY, DLG_AFRAID, 0
    .byte DLG_MAYOR, DLG_EVIL, DLG_WHERE, 0, 0, 0
    ds 12, 0
    .byte 0, DLG_WELCOME, DLG_GOOD_PLACE, DLG_PEACE, 0, 0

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
    lda #1
    sta saveStep
    jmp EnterAt

EnterAt subroutine          ; the player at the start of room `room`
    lda #76
    ldx room
    cpx #ROOM_PLANE
    bne .startX
    lda #29                 ; the plane: tile 3 of the bottom row (the middle one is a seat)
.startX
    ldy #152-PH
    cpx #ROOM_VILLAGE
    bne .start
    ldy #72                 ; the village entrance: in the middle
.start
    sta px
    sta opx
    sty py
    sty opy
    lda #0
    sta shn
    sta blocked
    sta probe
    sta CXCLR
    jmp LoadRoom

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
    sta talked
    sta ghostT
    sta tombs
    ldx #N_SLOTS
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


